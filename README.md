# southbag db

One shared database for all Southbag products, built on Cloudflare D1.

The account is capped at 10 D1 databases, and every product having its own database meant
ten silos that couldn't see each other. southbag db is the consolidation: one database,
every product a tenant, every user keyed by their Southbag Identity sub so products can
join on people directly.

## Conventions

- **Every table is prefixed with its product**: `scrobbler_users`, `code_mcp_call`.
  Index names are database-global in SQLite, so they carry the prefix too.
- **User ids are Southbag Identity subs.** Never a per-product user id.
- **Schema is managed centrally here**, in `schema/NNNN_<name>.sql`, applied with:
  `wrangler d1 execute southbag-db --remote --file schema/NNNN_<name>.sql`
  Product workers bind the database (`database_name: "southbag-db"`) but do not carry
  their own migrations. Add new tables and columns additively; products read current
  state, so never drop history a product still needs.
- **The vault is never a tenant.** Nothing that stores secrets joins the shared database.

## Tenants

| Product    | Tables              | Migrated    |
| ---------- | ------------------- | ----------- |
| code       | `code_mcp_call`     | 2026-12-09  |
| scrobbler  | `scrobbler_*` (8)   | 2026-12-09  |

## Adding a product

1. Add its tables (prefixed) as a new `schema/NNNN_<product>.sql` here.
2. Apply the file to `southbag-db` and import the product's existing rows.
3. Point the product's D1 binding at `southbag-db`, deploy, verify, then delete the old
   database so the slot comes back.
