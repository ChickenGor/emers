import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Converts an SVG asset into a BitmapDescriptor for Google Maps markers.
Future<BitmapDescriptor> getBitmapDescriptorFromSvg(
  String assetName, {
  Size size = const Size(100, 100),
}) async {
  // Use the vg API to load and render the SVG
  final pictureInfo = await vg.loadPicture(SvgAssetLoader(assetName), null);

  // Create an image from the picture
  final image = await pictureInfo.picture.toImage(
    size.width.toInt(),
    size.height.toInt(),
  );
  
  // Convert the image to PNG bytes
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  
  if (byteData == null) {
    return BitmapDescriptor.defaultMarker;
  }

  return BitmapDescriptor.bytes(byteData.buffer.asUint8List());
}
