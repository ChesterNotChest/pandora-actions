#!/usr/bin/env python3
"""Add the customer directory endpoint/schema to both OpenAPI snapshots.

This mirrors what springdoc emits for GET /api/customers/directory. It is a
one-shot helper for the add-app-customer-alphabet-index change; after the
backend can be started against MySQL, use scripts/ci/check_contract.py --refresh
to re-export canonically from the running server.
"""
import json
import sys
from pathlib import Path

PATH = "/api/customers/directory"
PATH_ITEM = {
    "get": {
        "operationId": "directory",
        "parameters": [
            {"in": "header", "name": "Authorization", "required": False,
             "schema": {"type": "string"}},
            {"in": "query", "name": "keyword", "required": False,
             "schema": {"type": "string"}},
            {"in": "query", "name": "page", "required": False,
             "schema": {"default": 0, "format": "int32", "type": "integer"}},
            {"in": "query", "name": "size", "required": False,
             "schema": {"default": 20, "format": "int32", "type": "integer"}},
        ],
        "responses": {
            "200": {
                "content": {"application/json": {
                    "schema": {"$ref": "#/components/schemas/ApiResponseCustomerDirectoryView"}
                }},
                "description": "OK",
            }
        },
        "tags": ["customer-controller"],
    }
}

SCHEMAS = {
    "ApiResponseCustomerDirectoryView": {
        "properties": {
            "data": {"$ref": "#/components/schemas/CustomerDirectoryView"},
            "error": {"$ref": "#/components/schemas/ApiError"},
            "success": {"type": "boolean"},
        },
        "type": "object",
    },
    "CustomerDirectoryView": {
        "properties": {
            "result": {"$ref": "#/components/schemas/PageResultCustomerDetail"},
            "sections": {
                "items": {"$ref": "#/components/schemas/CustomerDirectorySection"},
                "type": "array",
            },
        },
        "type": "object",
    },
    "CustomerDirectorySection": {
        "properties": {
            "count": {"format": "int64", "type": "integer"},
            "firstOffset": {"format": "int64", "type": "integer"},
            "key": {"type": "string"},
        },
        "type": "object",
    },
}

def update(path: Path) -> None:
    doc = json.loads(path.read_text(encoding="utf-8"))
    doc["paths"][PATH] = PATH_ITEM
    schemas = doc["components"]["schemas"]
    for name, schema in SCHEMAS.items():
        schemas[name] = schema
    # Keep insertion order stable: re-sort paths and schemas like the exporter.
    doc["paths"] = dict(sorted(doc["paths"].items()))
    doc["components"]["schemas"] = dict(sorted(schemas.items()))
    path.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"updated {path}")

if __name__ == "__main__":
    root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(".")
    update(root / "pandora_server/openapi.json")
    update(root / "pandora_actions/openapi/openapi.json")
