# Inspection Tracker

A small quality inspection app built with the **SAP Cloud Application Programming Model (CAP)**, **OData V4** and **SAP Fiori Elements**.

A quality team can plan inspections, record findings, and accept or reject a batch. All data in this project is made up.

![List of inspections](docs/list.jpg)

![Inspection details](docs/details.jpg)

## Features

- List and detail pages with filters, sorting and search
- Draft editing, so unfinished work is kept
- Findings with a severity and a corrective action
- Status flow with start, accept and reject actions

```mermaid
stateDiagram-v2
    [*] --> Open
    Open --> InProcess: start
    InProcess --> Accepted: accept
    InProcess --> Rejected: reject (with a reason)
```

## Business rules

The service checks these rules, so they also apply to direct API calls:

- An inspection can only be accepted when all critical and major findings are resolved.
- A finding can only be marked as resolved with a corrective action.
- A rejection needs a reason.
- Accepted and rejected inspections cannot be changed.
- Only open inspections can be deleted.
- Saving an old draft never overwrites a newer status.

## Run it

You need [Node.js](https://nodejs.org) 22.12 or newer, and an internet connection because the UI5 library loads from SAP's servers.

```bash
npm install
npm start
```

Then open <http://localhost:4004/inspections/webapp/index.html>.

The app uses an in-memory SQLite database, so the sample data is restored on every start.

## Test it

```bash
npm test
```

The tests call the OData service and cover the status flow, input checks, drafts and findings.

## Project structure

| Path | Content |
|---|---|
| `db/` | CDS data model and sample data |
| `srv/` | OData service and business rules |
| `app/` | Fiori Elements app and UI annotations |
| `_i18n/` | Labels and messages |
| `test/` | Service tests |

## Limits

This is a demo for local use. It has no login or user roles, and it is not set up for deployment. Next steps would be roles for inspectors and supervisors, and deployment to SAP BTP with SAP HANA Cloud.

## License

[MIT](LICENSE)
