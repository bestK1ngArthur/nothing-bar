"""RED contract for Nothing Ear (note) model selection.

Run from the repository root: python3 Scripts/check-ear-note.py

This reads the app's production catalog and persistence source. It needs no
package resolution, device, asset download, or Xcode build.
"""

from pathlib import Path
import re
import unittest


ROOT = Path(__file__).resolve().parents[1]
CATALOG = (ROOT / "NothingBar/Models/DeviceModelSelection.swift").read_text()
STORE = (ROOT / "NothingBar/Models/DeviceModelSelectionStore.swift").read_text()
SETUP = (ROOT / "NothingBar/Features/DeviceSetup/DeviceSetupView.swift").read_text()
BAR_HEADER = (ROOT / "NothingBar/Features/Bar/BarHeaderView.swift").read_text()
SETTINGS_HEADER = (ROOT / "NothingBar/Features/Settings/Device/SettingsDeviceHeaderView.swift").read_text()
BAR = (ROOT / "NothingBar/Features/Bar/BarView.swift").read_text()
TOOLS = (ROOT / "NothingBar/Features/Settings/Device/SettingsDeviceToolsView.swift").read_text()


def catalog_rows():
    # Catalog entries are one line each. Match only the stable ID and model;
    # presentation assets may change when a generic image becomes available.
    return re.findall(
        r'^\s*\.init\(id: "([^"]+)", model: (\.[A-Za-z0-9]+(?:\([^)]*\))?)',
        CATALOG,
        re.MULTILINE,
    )


class EarNoteSelectionContract(unittest.TestCase):
    def test_existing_selector_and_persistence_controls(self):
        rows = catalog_rows()
        ids = [row[0] for row in rows]
        models = [row[1] for row in rows]
        self.assertEqual(len(ids), len(set(ids)), "catalog IDs must be unique")
        self.assertEqual(len(models), len(set(models)), "catalog models must be unique")
        for expected in (
            ("ear.black", ".ear(.black)"),
            ("earA.black", ".earA(.black)"),
            ("headphone1.black", ".headphone1(.black)"),
            ("cmfBudsPro2.black", ".cmfBudsPro2(.black)"),
        ):
            self.assertIn(expected, rows)

        # These are the production lookup, save, and reload paths used by the
        # setup view. The catalog pairs above establish their roundtrip inputs.
        self.assertIn('all.first { $0.id == id }', CATALOG)
        self.assertIn('all.first { $0.model == model }', CATALOG)
        self.assertIn('DeviceModelSelection.selection(for: selectionID)', STORE)
        self.assertIn('selectionID: selection.id', STORE)
        self.assertIn('payload.records[identity]', STORE)
        self.assertIn('JSONEncoder().encode(payload)', STORE)
        self.assertIn('JSONDecoder().decode(Payload.self, from: data)', STORE)
        self.assertIn('ForEach(DeviceModelCatalog.all)', SETUP)

    def test_existing_generic_image_and_capability_controls(self):
        for header in (BAR_HEADER, SETTINGS_HEADER):
            self.assertIn('if let deviceImage = model?.deviceImage', header)
            self.assertIn('Image(systemName: "headphones")', header)
        for capability in ('supportsNoiseCancellation', 'supportsSpatialAudio'):
            self.assertIn(f'model.{capability}', BAR)
        for capability in ('supportsLowLatency', 'supportsInEarDetection', 'supportsRingBuds'):
            self.assertIn(f'model.{capability}', TOOLS)

    def test_ear_note_is_selectable_and_roundtrips_by_id_and_model(self):
        rows = catalog_rows()
        self.assertEqual(
            [model for selection_id, model in rows if selection_id == "earNote"],
            [".earNote"],
            "Nothing Ear (note) must have one stable, no-payload catalog entry",
        )
        self.assertEqual(
            [selection_id for selection_id, model in rows if model == ".earNote"],
            ["earNote"],
            "model lookup must resolve to the persisted selection ID",
        )


if __name__ == "__main__":
    unittest.main()
