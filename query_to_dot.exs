#!/usr/bin/env elixir

defmodule QueryToDot do
  @moduledoc """
  Convert PostgreSQL roles and permissions query output to GraphViz DOT format.
  """

  defmodule State do
    defstruct roles: %{}, memberships: [], db_grants: %{}
  end

  def main(_args \\ []) do
    IO.stream(:stdio, :line)
    |> Enum.reduce(%State{}, &parse_line/2)
    |> generate_dot()
  end

  defp parse_line(line, state) do
    case String.trim(line) |> String.split(",") do
      ["ROLE", role_name, is_superuser, can_create_role, can_create_db, can_login, is_replication | _] ->
        role_attrs = %{
          is_superuser: is_superuser == "t",
          can_create_role: can_create_role == "t",
          can_create_db: can_create_db == "t",
          can_login: can_login == "t",
          is_replication: is_replication == "t"
        }
        %{state | roles: Map.put(state.roles, role_name, role_attrs)}

      ["MEMBERSHIP", member_role, parent_role, admin_option, grantor_role | _] ->
        membership = %{
          member: member_role,
          parent: parent_role,
          admin_option: admin_option == "t",
          grantor: grantor_role
        }
        %{state | memberships: [membership | state.memberships]}

      ["DBGRANT", role_name, database_name, privilege, is_grantable | _] ->
        grant = %{
          privilege: privilege,
          is_grantable: is_grantable == "t"
        }

        db_grants = Map.update(
          state.db_grants,
          role_name,
          %{database_name => [grant]},
          fn role_grants ->
            Map.update(role_grants, database_name, [grant], fn grants ->
              [grant | grants]
            end)
          end
        )

        %{state | db_grants: db_grants}

      _ ->
        state
    end
  end

  defp generate_dot(state) do
    IO.puts("digraph pg_roles {")
    IO.puts("  rankdir=LR;")
    IO.puts("  node [shape=box, style=rounded];")
    IO.puts("  edge [fontsize=10];")
    IO.puts("")

    # Generate role nodes
    IO.puts("  // Role nodes")
    Enum.each(state.roles, fn {role_name, attrs} ->
      generate_role_node(role_name, attrs, Map.get(state.db_grants, role_name, %{}))
    end)

    IO.puts("")

    # Generate membership edges
    IO.puts("  // Role memberships")
    Enum.each(state.memberships, fn membership ->
      generate_membership_edge(membership)
    end)

    IO.puts("}")
  end

  defp generate_role_node(role_name, attrs, db_grants) do
    # Build label with role attributes
    label_parts = ["<b>#{escape_html(role_name)}</b>"]

    flags = []
    if attrs.is_superuser, do: flags = flags ++ ["SUPERUSER"]
    if attrs.can_create_role, do: flags = flags ++ ["CREATEROLE"]
    if attrs.can_create_db, do: flags = flags ++ ["CREATEDB"]
    if attrs.can_login, do: flags = flags ++ ["LOGIN"]
    if attrs.is_replication, do: flags = flags ++ ["REPLICATION"]

    label_parts = if flags != [], do: label_parts ++ ["<br/>" <> Enum.join(flags, ", ")], else: label_parts

    # Add database grants to label
    label_parts = Enum.reduce(db_grants, label_parts, fn {db_name, grants}, acc ->
      privs = Enum.map(grants, & &1.privilege) |> Enum.join(", ")
      acc ++ ["<br/><i>#{escape_html(db_name)}: #{privs}</i>"]
    end)

    label = Enum.join(label_parts)

    # Color nodes based on attributes
    {color, fillcolor} = cond do
      attrs.is_superuser -> {"red", "#ffcccc"}
      attrs.can_login -> {"blue", "#ccccff"}
      true -> {"green", "#ccffcc"}
    end

    IO.puts(~s(  "#{escape_dot(role_name)}" [label=<#{label}>, color="#{color}", fillcolor="#{fillcolor}", style="rounded,filled"];))
  end

  defp generate_membership_edge(membership) do
    label = if membership.admin_option, do: "INHERIT (ADMIN)", else: "INHERIT"
    color = if membership.admin_option, do: "orange", else: "black"

    IO.puts(~s(  "#{escape_dot(membership.parent)}" -> "#{escape_dot(membership.member)}" [label="#{label}", color="#{color}"];))
  end

  defp escape_html(text) do
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
  end

  defp escape_dot(text) do
    String.replace(text, "\"", "\\\"")
  end
end

QueryToDot.main(System.argv())
