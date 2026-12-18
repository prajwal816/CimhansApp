# Patient web app prototype (v0) — superseded

This folder holds the first prototype built before the CIMHANS Care master plan existed: a
patient-facing web app that stored everything in the browser (no backend, no accounts).

**Status: archived. Do not extend it.** CIMHANS Care (see the repository `README.md` and
`docs/`) replaces it.

Why it is kept:

- It shows early ideas for parent-facing content (service catalogue, milestone checklist,
  calming exercises, helpline screen) that may be reused as content in CIMHANS Care.

Known differences from the CIMHANS Care rules:

- It uses a teal colour scheme and a placeholder icon drawn for the prototype. CIMHANS Care must
  use only the **official CIMHANS logo** and the black / charcoal / light grey / white palette.
- It has no authentication, no server and no access control.
- Its milestone checklist was never reviewed by a CIMHANS clinician.

Run it locally (optional):

```powershell
python -m http.server 5173 --directory prototypes/patient-pwa-v0
```

Delete this folder whenever it is no longer useful.
