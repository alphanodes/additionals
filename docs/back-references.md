# Back References

A custom field that refers to a record, for example to a contact, shows on the page of that record where it is used. The administrator turns this on for each field with "Show at the linked record". The number links to the list of these entries if the field is also "Used as a filter", otherwise it stands alone.

Entries are counted with the query class of their list. So the number is always the one the linked list shows, and the visibility of entries and fields is that of the query. Do not count in another way. Entries of every status count.

## Source: entries that carry the field

A plugin registers its entity in the `setup` of the plugin. Issues are registered by additionals.

```ruby
Additionals::BackReferences.register 'DbEntry', query: 'DbEntryQuery', url: :db_entries_url, project_module: :db
```

- `query`: needs a public `base_scope` and has to offer custom fields as filters.
- `url`: route helper of the list over all projects. It is the `_url` helper because mails, which can contain back references through a wiki macro, have no `_path` helpers.
- `project_module`: nothing is shown while the module is disabled for all projects.
- `list_allowed` (optional): lambda that tells whether the current user may open that list. If not, the number is shown without a link.

## Target: record the field refers to

The custom field format returns `true` for `back_references_supported?` (see `Additionals::Concerns::RecordListFormat`), and the page of the record renders a line for each field at the end of its attributes. Without any reference nothing is rendered.

If the attributes are a list in the sidebar:

```slim
ul.sidebar-attributes
  = render 'additionals/back_references', record: @contact
```

If they are rows in the content area, inside `.attributes`:

```slim
= render 'additionals/back_reference_rows', record: @db_entry
```
