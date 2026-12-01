part of 'render_sliver_reader_list.dart';

/// Placements: which jump or anchor this pass fulfils, and the scroll
/// offset correction that puts it at its alignment.
extension _Placing on RenderSliverReaderList {
  /// A pending jump, else a newly set anchor, when its item is loaded.
  /// An anchor whose item vanished is placed again when it returns.
  _Placement? _placement() {
    if (_jump case final jump? when jump.serial != _fulfilledJumpSerial) {
      if (_model.indexOfId(jump.id) != null) {
        _fulfilledJumpSerial = jump.serial;
        return _Placement(jump.id, jump.alignment, jump.trailingEdge);
      }
    }
    if (_anchor case final anchor?) {
      if (_model.indexOfId(anchor.id) == null) {
        _placedAnchorId = null;
      } else if (_placedAnchorId != anchor.id) {
        _placedAnchorId = anchor.id;
        return _Placement(anchor.id, anchor.alignment, false, isAnchor: true);
      }
    }
    return null;
  }

  /// The correction that puts [placement]'s edge at its alignment, a
  /// fraction of the sliver's paint area, with the seed laid out.
  ///
  /// A placement never moves the list past its origin: when the target
  /// would need it (the item sits within its alignment of the origin),
  /// or when the whole list fits the viewport, the list rests at the
  /// origin, spacers included. An anchor placed so means "the end", as
  /// one on the item at the origin does: it never pins, so later height
  /// changes and new items push in instead of moving the list out of
  /// its range.
  double _placementDelta(_Placement placement, _Seed seed, double extent) {
    final c = constraints;
    final edge = placement.trailingEdge ? seed.offset + extent : seed.offset;
    final remaining = c.remainingPaintExtent;
    final viewport = c.viewportMainAxisExtent;
    final wanted = edge - placement.alignment * remaining;
    final fits =
        c.precedingScrollExtent + _model.totalExtent <=
        viewport + precisionErrorTolerance;
    final atOrigin = fits || wanted < 0;
    if (placement.isAnchor) {
      _anchorMeansEnd = atOrigin || _model.indexOfId(placement.id) == 0;
    }
    _referenceId = _anchorMeansEnd && placement.isAnchor ? null : placement.id;
    if (!atOrigin) return wanted - c.scrollOffset;
    final pixelsNow =
        c.precedingScrollExtent + c.scrollOffset - (viewport - remaining);
    return -pixelsNow;
  }
}
