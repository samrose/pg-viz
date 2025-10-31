# PostgreSQL Roles and Permissions Visualizer

A Nix flake that generates GraphViz visualizations of PostgreSQL roles, memberships, and database permissions.

## Features

- Visualizes all PostgreSQL roles with their attributes (SUPERUSER, LOGIN, CREATEDB, etc.)
- Shows role membership hierarchies with inheritance relationships
- Displays database-level grants for each role
- Color-coded nodes:
  - Red: Superuser roles
  - Blue: Login roles
  - Green: Group roles (no login)
- Outputs to multiple formats: SVG, PNG, PDF, or DOT

## Prerequisites

- Nix with flakes enabled
- Access to a PostgreSQL database

## Usage

### Quick Start

```bash
# Generate an SVG visualization (default)
nix run . -- output.svg

# Generate PNG
nix run . -- output.png

# Generate PDF
nix run . -- output.pdf

# Generate DOT file only
nix run . -- output.dot
```

### Database Connection

Set PostgreSQL connection parameters using environment variables:

```bash
export PGHOST=localhost
export PGPORT=5432
export PGDATABASE=postgres
export PGUSER=postgres
export PGPASSWORD=yourpassword

nix run . -- pg-roles.svg
```

Or use a connection string:

```bash
export PGHOST=myserver.example.com
nix run . -- visualization.svg
```

### Development Shell

Enter the development environment with all tools available:

```bash
nix develop

# Then run the visualizer
pg-viz output.svg
```

## How It Works

1. **SQL Query**: Queries PostgreSQL system catalogs to extract:
   - All roles and their attributes (`pg_roles`)
   - Role memberships (`pg_auth_members`)
   - Database-level grants (`pg_database.datacl`)

2. **Elixir Processing**: The `query_to_dot.exs` script converts CSV output to DOT format

3. **GraphViz Rendering**: Converts DOT to your chosen output format

## Example Output

The visualization shows:
- **Role nodes** with attributes and database grants
- **Arrows** indicating role membership (inheritance)
- **Orange arrows** for admin option grants
- **Labels** showing inherited privileges

## Files

- `flake.nix` - Nix flake configuration with dependencies
- `query_to_dot.exs` - Elixir escript to convert query results to DOT format

## Requirements

The flake includes:
- PostgreSQL client (`psql`)
- Elixir runtime
- GraphViz (`dot`)

All dependencies are automatically provided by Nix.
