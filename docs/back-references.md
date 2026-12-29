# Back References

A custom field that refers to a record, for example to a contact, shows on the page of that record where it is used. The administrator turns this on for each field with "Show at the linked record", which also needs "Used as a filter".

Entries are counted with the query class of their list. So the number is always the one the linked list shows, and the visibility of entries and fields is that of the query. Do not count in another way.

## Source: entries that carry the field

A plugin registers its entity in the `setup` of the plugin. Issues are registered by additionals.

```ruby
Additionals::BackReferences.register 'DbEntry',
                                     query: 'DbEntryQuery',
                                     path: :db_entries_path,
                                     filters: { 'status_id' => ['=', ['0']] }
```

The query needs a public `base_scope` and has to offer custom fields as filters. The route helper named by `path` has to be available on every page that shows back references.

## Target: record the field refers to

The custom field format returns `true` for `back_references_supported?` (see `Additionals::Concerns::RecordListFormat`), and the page of the record renders a line for each field in the attribute list of its sidebar, a `<ul>`. Without any reference nothing is rendered.

```slim
ul.sidebar-attributes
  = render 'additionals/back_references', record: @contact
```
