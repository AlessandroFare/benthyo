/// True when a list scrolled near its end should ask for the next page.
///
/// [loaded] is how many rows the list holds and [pages] how many pages have been
/// requested. A last page that came back full (`loaded >= pages * pageSize`)
/// means more may follow; a short one means the table ended, so asking again
/// would only repeat the same request.
bool shouldLoadNextPage({
  required int loaded,
  required int pages,
  required int pageSize,
  required double extentAfter,
  int maxPages = 200,
  double threshold = 400,
}) {
  if (pages >= maxPages) return false;
  if (loaded < pages * pageSize) return false;
  return extentAfter < threshold;
}