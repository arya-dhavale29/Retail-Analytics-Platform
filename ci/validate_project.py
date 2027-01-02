"""Quality checks for the Retail Analytics Platform repository.

Runs on every push and pull request through GitHub Actions.
Uses only the Python standard library. Run locally with:  python ci/validate_project.py
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1]
MODEL = ROOT / "powerbi" / "retail_analytics.SemanticModel" / "definition"
REPORT = ROOT / "powerbi" / "retail_analytics.Report" / "definition"

EXPECTED_MODES = {
    "FACT_SALES": "directQuery",
    "AGG_SALES_DAILY": "import",
    "fact_delivery_daily": "import",
    "DIM_DATE": "dual",
    "DIM_MARKET": "dual",
    "DIM_PRODUCT": "dual",
    "SECURITY_USER_REGION": "dual",
}
SECRET_PATTERNS = {
    "Databricks token": r"dapi[0-9a-f]{20,}",
    "Access token": r"eyJ[A-Za-z0-9_-]{20,}",
    "Private key": r"BEGIN [A-Z ]*PRIVATE KEY",
}
EMAIL = r"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}"
TEXT_FILES = {".tmdl", ".json", ".sql", ".ipynb", ".md", ".py", ".yml", ".pbip", ".pbir", ".pbism"}


def unquote(name):
    name = name.strip()
    return name[1:-1].replace("''", "'") if name.startswith("'") and name.endswith("'") else name


def read(path):
    return path.read_text(encoding="utf-8-sig")


def load_model():
    """Return {table: {columns, measures, mode, text}} from the TMDL files."""
    tables = {}
    for path in sorted((MODEL / "tables").glob("*.tmdl")):
        text = read(path)
        table = unquote(re.search(r"^table (.+)$", text, re.M).group(1))
        mode = re.search(r"^\t\tmode: (\w+)", text, re.M)
        tables[table] = {
            "columns": {unquote(c.split("=")[0]) for c in re.findall(r"^\tcolumn (.+)$", text, re.M)},
            "measures": {unquote(m) for m in re.findall(r"^\tmeasure ('(?:[^']|'')+'|[^=\n]+?)\s*=", text, re.M)},
            "mode": mode.group(1) if mode else None,
            "text": text,
        }
    return tables


def check_json():
    errors = []
    for path in ROOT.rglob("*"):
        if ".git" in path.parts or path.suffix not in {".json", ".ipynb", ".pbip", ".pbir", ".pbism"}:
            continue
        try:
            json.loads(read(path))
        except ValueError as error:
            errors.append(f"{path.relative_to(ROOT)}: {error}")
    return errors


def check_secrets():
    errors = []
    for path in ROOT.rglob("*"):
        if ".git" in path.parts or not path.is_file():
            continue
        name = path.relative_to(ROOT)
        if path.suffix in {".pbix", ".p8", ".pem", ".key", ".env"} or path.name in {".env", "cache.abf"}:
            errors.append(f"{name}: this file type must not be committed")
        if path.suffix in TEXT_FILES:
            text = read(path)
            errors += [f"{name}: possible {label}" for label, rule in SECRET_PATTERNS.items() if re.search(rule, text)]
            errors += [f"{name}: real email address" for e in re.findall(EMAIL, text) if not e.lower().endswith("@example.com")]
    return errors


def check_storage_modes(tables):
    return [
        f"{table}: expected {mode}, found {tables.get(table, {}).get('mode')}"
        for table, mode in EXPECTED_MODES.items()
        if tables.get(table, {}).get("mode") != mode
    ]


def check_relationships(tables):
    errors = []
    text = read(MODEL / "relationships.tmdl")
    ends = re.findall(r"^\t(?:from|to)Column: ('(?:[^']|'')+'|[^.\n]+)\.(.+)$", text, re.M)
    for table, column in ends:
        table, column = unquote(table), unquote(column)
        if column not in tables.get(table, {}).get("columns", set()):
            errors.append(f"{table}.{column} does not exist")
    count = len(re.findall(r"^relationship ", text, re.M))
    if count != 8:
        errors.append(f"expected 8 relationships, found {count}")
    return errors


def check_aggregations(tables):
    text = tables["AGG_SALES_DAILY"]["text"]
    errors = []
    for column in ("NET_AMOUNT", "COST_AMOUNT", "GROSS_AMOUNT", "QUANTITY"):
        block = re.search(rf"^\tcolumn {column}$(.*?)(?=^\tcolumn |^\tpartition )", text, re.M | re.S)
        if not block or f"baseColumn: FACT_SALES.{column}\n" not in block.group(1):
            errors.append(f"{column} is not mapped to FACT_SALES.{column}")
    return errors


def check_measures(tables):
    errors = []
    measures = set().union(*(t["measures"] for t in tables.values()))
    text = tables["_Measures"]["text"].split("\tpartition ")[0]
    for table, column in re.findall(r"('[^'\n]+'|\b\w+)\[([^\]]+)\]", text):
        table = unquote(table)
        if table in tables and column not in tables[table]["columns"] | tables[table]["measures"]:
            errors.append(f"{table}[{column}] does not exist")
        if table not in tables:
            errors.append(f"table {table} does not exist")
    for name in re.findall(r"(?<![\w'])\[([^\]]+)\]", text):
        if name not in measures:
            errors.append(f"measure [{name}] does not exist")
    return errors


def check_security():
    roles = list((MODEL / "roles").glob("*.tmdl"))
    rule = "tablePermission SECURITY_USER_REGION = [USER_EMAIL] = USERPRINCIPALNAME ()"
    return [] if any(rule in read(r) for r in roles) else ["the Regional Access rule is missing or has changed"]


def check_visuals(tables):
    """Every field used in the report must exist in the model."""
    errors = []

    def walk(node, where):
        if isinstance(node, dict):
            for kind, group in (("Column", "columns"), ("Measure", "measures")):
                field = node.get(kind)
                if isinstance(field, dict) and "Property" in field:
                    table = field.get("Expression", {}).get("SourceRef", {}).get("Entity")
                    if table and field["Property"] not in tables.get(table, {}).get(group, set()):
                        errors.append(f"{where}: {table}[{field['Property']}] does not exist")
            for value in node.values():
                walk(value, where)
        elif isinstance(node, list):
            for value in node:
                walk(value, where)

    for path in REPORT.glob("pages/*/visuals/*/visual.json"):
        page = json.loads(read(path.parents[2] / "page.json"))["displayName"].strip()
        walk(json.loads(read(path)), f"page '{page}'")
    return errors


def main():
    errors = check_json()
    results = [("Files are valid JSON", errors), ("No secrets, private files or real emails", check_secrets())]
    if not errors:
        tables = load_model()
        results += [
            ("Storage modes are correct", check_storage_modes(tables)),
            ("Relationships point to real columns", check_relationships(tables)),
            ("Summary table is mapped correctly", check_aggregations(tables)),
            ("Measures use fields that exist", check_measures(tables)),
            ("Row-level security rule is in place", check_security()),
            ("Report visuals use fields that exist", check_visuals(tables)),
        ]
    for name, problems in results:
        print("PASS" if not problems else "FAIL", "-", name)
        for problem in sorted(set(problems)):
            print("       ", problem)
    failed = sum(bool(problems) for _, problems in results)
    print(f"\n{len(results) - failed} of {len(results)} checks passed")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
