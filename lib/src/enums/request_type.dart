enum RequestType {
  create,
  update,
  progress_ticket,
  delete,
  move,
  assign,
  update_acl,

  /// csdmart 1.8.3+: adds to a jsonl or csv attachment; see `Dmart.append`.
  append,
}
