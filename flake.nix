{
  description = "PostgreSQL roles and permissions visualizer";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};

        # Script to query PostgreSQL and generate GraphViz visualization
        pg-viz = pkgs.writeShellScriptBin "pg-viz" ''
          set -euo pipefail

          # Database connection parameters
          DB_HOST="''${PGHOST:-localhost}"
          DB_PORT="''${PGPORT:-5432}"
          DB_NAME="''${PGDATABASE:-postgres}"
          DB_USER="''${PGUSER:-postgres}"
          OUTPUT_FILE="''${1:-pg-roles.svg}"

          echo "Connecting to PostgreSQL at $DB_HOST:$DB_PORT/$DB_NAME as $DB_USER"

          # Generate DOT file from PostgreSQL query
          ${pkgs.postgresql}/bin/psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d "$DB_NAME" -t -A -F"," << 'EOF' | ${pkgs.elixir}/bin/elixir ${./query_to_dot.exs} > pg-roles.dot
          -- Query to get role membership and grants
          WITH RECURSIVE role_tree AS (
            -- Get all roles
            SELECT
              r.rolname as role_name,
              r.rolsuper as is_superuser,
              r.rolcreaterole as can_create_role,
              r.rolcreatedb as can_create_db,
              r.rolcanlogin as can_login,
              r.rolreplication as is_replication,
              r.rolconnlimit as conn_limit,
              r.oid as role_oid
            FROM pg_catalog.pg_roles r
          ),
          role_memberships AS (
            -- Get role memberships (who is a member of which role)
            SELECT
              member.rolname as member_role,
              grantor.rolname as grantor_role,
              parent.rolname as parent_role,
              m.admin_option
            FROM pg_catalog.pg_auth_members m
            JOIN pg_catalog.pg_roles member ON m.member = member.oid
            JOIN pg_catalog.pg_roles parent ON m.roleid = parent.oid
            JOIN pg_catalog.pg_roles grantor ON m.grantor = grantor.oid
          ),
          database_grants AS (
            -- Get database-level grants
            SELECT
              d.datname as database_name,
              r.rolname as role_name,
              (aclexplode(d.datacl)).privilege_type as privilege,
              (aclexplode(d.datacl)).is_grantable as is_grantable
            FROM pg_catalog.pg_database d
            CROSS JOIN pg_catalog.pg_roles r
            WHERE d.datacl IS NOT NULL
              AND r.oid = ANY(ARRAY(SELECT (aclexplode(d.datacl)).grantee))
          )
          -- Output roles
          SELECT 'ROLE' as type, role_name, is_superuser::text, can_create_role::text,
                 can_create_db::text, can_login::text, is_replication::text, NULL as extra1, NULL as extra2, NULL as extra3
          FROM role_tree
          UNION ALL
          -- Output role memberships
          SELECT 'MEMBERSHIP' as type, member_role, parent_role, admin_option::text,
                 grantor_role, NULL as col6, NULL as col7, NULL as col8, NULL as col9, NULL as col10
          FROM role_memberships
          UNION ALL
          -- Output database grants
          SELECT 'DBGRANT' as type, role_name, database_name, privilege,
                 is_grantable::text, NULL as col6, NULL as col7, NULL as col8, NULL as col9, NULL as col10
          FROM database_grants
          ORDER BY type, role_name;
          EOF

          echo "Generated DOT file: pg-roles.dot"

          # Convert DOT to output format
          EXTENSION="''${OUTPUT_FILE##*.}"

          case "$EXTENSION" in
            svg)
              ${pkgs.graphviz}/bin/dot -Tsvg pg-roles.dot -o "$OUTPUT_FILE"
              ;;
            png)
              ${pkgs.graphviz}/bin/dot -Tpng pg-roles.dot -o "$OUTPUT_FILE"
              ;;
            pdf)
              ${pkgs.graphviz}/bin/dot -Tpdf pg-roles.dot -o "$OUTPUT_FILE"
              ;;
            dot)
              mv pg-roles.dot "$OUTPUT_FILE"
              ;;
            *)
              echo "Unsupported format: $EXTENSION (supported: svg, png, pdf, dot)"
              exit 1
              ;;
          esac

          echo "Generated visualization: $OUTPUT_FILE"
        '';

      in
      {
        packages = {
          default = pg-viz;
          pg-viz = pg-viz;
        };

        apps = {
          default = {
            type = "app";
            program = "${pg-viz}/bin/pg-viz";
          };
        };

        devShells.default = pkgs.mkShell {
          buildInputs = [
            pkgs.postgresql
            pkgs.graphviz
            pkgs.elixir
          ];

          shellHook = ''
            echo "PostgreSQL roles visualizer development environment"
            echo "Usage: pg-viz [output-file.svg]"
            echo ""
            echo "Set database connection with environment variables:"
            echo "  PGHOST, PGPORT, PGDATABASE, PGUSER, PGPASSWORD"
          '';
        };
      }
    );
}
