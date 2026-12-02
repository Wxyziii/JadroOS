import json
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

from jsonschema import Draft202012Validator


ROOT = Path(__file__).resolve().parents[1]
SCHEMA = json.loads((ROOT / "contract.schema.json").read_text(encoding="utf-8"))
FIXTURES = json.loads((ROOT / "fixtures.json").read_text(encoding="utf-8"))


def validator(definition):
    return Draft202012Validator({**SCHEMA, "$ref": f"#/$defs/{definition}"})


class SearchContractTests(unittest.TestCase):
    def test_dbus_signatures(self):
        node = ET.parse(ROOT / "org.jadroos.Search1.xml").getroot()
        self.assertEqual(node.attrib, {"name": "/org/jadroos/Search1"})
        interface, = node.findall("interface")
        self.assertEqual(interface.attrib, {"name": "org.jadroos.Search1"})
        methods = {
            method.attrib["name"]: [
                (arg.attrib["direction"], arg.attrib["name"], arg.attrib["type"])
                for arg in method.findall("arg")
            ]
            for method in interface.findall("method")
        }
        self.assertEqual(methods, {
            "Search": [
                ("in", "query", "s"), ("in", "generation", "u"), ("in", "limit", "u"),
                ("out", "generation", "u"), ("out", "results", "a(ssssss)"),
            ],
            "Cancel": [("in", "generation", "u"), ("out", "cancelled", "b")],
            "Activate": [("in", "actionToken", "s"), ("in", "waylandActivationToken", "s")],
            "GetCapabilities": [("out", "fileIndexEnabled", "b")],
        })
        self.assertEqual(len(interface), len(methods))

    def test_query_fixtures(self):
        Draft202012Validator.check_schema(SCHEMA)
        for case in FIXTURES["queries"]:
            with self.subTest(case=case["name"]):
                request = case["request"]
                self.assertNotEqual("response" in case, "error" in case)
                if "error" in case:
                    validator("error").validate(case["error"])
                    self.assertEqual(
                        validator("request").is_valid(request),
                        case["error"] != "InvalidQuery",
                    )
                    continue
                validator("request").validate(request)
                response = case["response"]
                validator("response").validate(response)
                self.assertEqual(response["generation"], request["generation"])
                results = response["results"]
                self.assertLessEqual(len(results), request["limit"])
                identities = {(row["kind"], row["id"]) for row in results}
                self.assertEqual(len(identities), len(results))
                if not case["fileIndexEnabled"]:
                    self.assertTrue(all(row["kind"] != "file" for row in results))
                if not request["query"].strip():
                    self.assertEqual(results, [])
                if case["name"] == "application-first":
                    self.assertEqual([row["kind"] for row in results],
                                     ["application", "setting", "file"])

    def test_invalid_fields(self):
        for invalid in (
            {"generation": 0}, {"generation": 2**32}, {"generation": True},
            {"limit": 0}, {"limit": 51}, {"query": "a" * 257},
            {"query": "a\0b"}, {"provider": "remote"},
        ):
            with self.subTest(invalid=invalid):
                request = {"query": "notes", "generation": 1, "limit": 5}
                self.assertFalse(validator("request").is_valid(request | invalid))
        result = FIXTURES["queries"][0]["response"]["results"][0]
        for invalid in (
            {"kind": "provider"}, {"icon": "/tmp/icon"},
            {"actionToken": "open file"}, {"actionToken": "x" * 22 + "\n"},
            {"icon": "icon\n"}, {"path": "/home/example/notes"},
        ):
            with self.subTest(invalid=invalid):
                self.assertFalse(validator("result").is_valid(result | invalid))

    def test_activation_and_fallback_fixtures(self):
        for case in FIXTURES["activation"]:
            with self.subTest(case=case["name"]):
                validator("activation").validate(case["request"])
                self.assertNotEqual("opened" in case, "error" in case)
                if "error" in case:
                    validator("error").validate(case["error"])
                else:
                    self.assertIs(case["opened"], True)
        for case in FIXTURES["uiFallbacks"]:
            with self.subTest(case=case["name"]):
                result = case["result"]
                self.assertFalse(validator("result").is_valid(result))
                validator("result").validate(result | {"kind": "application"})
                self.assertIs(case["render"], False)

    def test_ui_transcripts(self):
        for transcript in FIXTURES["transcripts"]:
            with self.subTest(transcript=transcript["name"]):
                newest = 0
                pending = {}
                cancelled = set()
                for event in transcript["events"]:
                    if "send" in event:
                        request = event["send"]
                        validator("request").validate(request)
                        generation = request["generation"]
                        self.assertGreater(generation, newest)
                        newest = generation
                        pending[generation] = request["limit"]
                    elif "cancel" in event:
                        generation = event["cancel"]
                        expected = generation == newest and generation in pending
                        expected = expected and generation not in cancelled
                        self.assertIs(event["cancelled"], expected)
                        if expected:
                            cancelled.add(generation)
                    elif "response" in event:
                        response = event["response"]
                        validator("response").validate(response)
                        generation = response["generation"]
                        self.assertLessEqual(len(response["results"]), pending.pop(generation))
                        self.assertIs(event["show"], generation == newest
                                      and generation not in cancelled)
                    else:
                        validator("error").validate(event["error"])
                        generation = event["generation"]
                        pending.pop(generation)
                        expected = "Cancelled" if generation in cancelled else "StaleGeneration"
                        self.assertEqual(event["error"], expected)
                        self.assertIs(event["show"], False)
                self.assertEqual(pending, {})


if __name__ == "__main__":
    unittest.main()
