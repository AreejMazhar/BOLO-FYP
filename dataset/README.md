# Datasets
- `synthetic_demo/` — SYNTHETIC_DEMO_ONLY metadata, no audio. For pipeline demos and tests. **Never** train/evaluate or report WER/CER from it.
- `real_child_speech/`, `adult_reference/` — empty; use `metadata_template.csv`. Only add recordings with documented guardian consent / ethics approval; never commit them to public repos.
- Tools: `scripts/validate_dataset.py`, `scripts/preprocess_dataset.py`.
