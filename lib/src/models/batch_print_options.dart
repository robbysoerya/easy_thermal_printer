import 'dart:math' as math;

/// Slice descriptor emitted by [BatchPrintOptions.ranges].
class BatchSlice {
  const BatchSlice({
    required this.start,
    required this.end,
    required this.isLast,
  });

  final int start;
  final int end;
  final bool isLast;
}

/// Controls splitting large receipts into smaller sequential print batches.
class BatchPrintOptions {
  const BatchPrintOptions(
    int iterations, {
    this.delay = Duration.zero,
    this.feedCount = 0,
    this.useCut = false,
  })  : assert(iterations > 0, 'iterations must be greater than zero.'),
        _iterations = iterations,
        _n = null;

  const BatchPrintOptions.perNContent(
    int n, {
    this.delay = Duration.zero,
    this.feedCount = 0,
    this.useCut = false,
  })  : assert(n > 0, 'n must be greater than zero.'),
        _n = n,
        _iterations = null;

  static const BatchPrintOptions full = BatchPrintOptions(1);

  final int? _iterations;
  final int? _n;

  /// Pause awaited between consecutive batches.
  final Duration delay;

  /// Line feed count appended to intermediate batches.
  final int feedCount;

  /// Whether intermediate batches append a paper cut command.
  final bool useCut;

  /// Yields non-empty [BatchSlice] ranges covering `[0, contentLength)`.
  Iterable<BatchSlice> ranges(int contentLength) sync* {
    if (contentLength <= 0) {
      yield const BatchSlice(start: 0, end: 0, isLast: true);
      return;
    }

    final int chunkSize = _n != null
        ? math.max(1, _n)
        : math.max(1, (contentLength / math.max(1, _iterations!)).ceil());

    int start = 0;
    while (start < contentLength) {
      final int end = math.min(start + chunkSize, contentLength);
      final bool isLast = end >= contentLength;
      yield BatchSlice(start: start, end: end, isLast: isLast);
      start = end;
    }
  }

  /// Legacy generator yielding `[start, end, isLast]` lists.
  Iterable<List<Object>> getStartEnd(int contentLength) sync* {
    for (final BatchSlice slice in ranges(contentLength)) {
      yield <Object>[slice.start, slice.end, slice.isLast];
    }
  }
}
