//panorama_isolate.dart
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;
import 'package:opencv_dart/opencv_dart.dart' as Interpolation;

/// A utility class for stitching panoramas in an isolate.
class PanoramaIsolate {
  static const String kImagePaths = 'imagePaths';
  static const String kSuccess = 'success';
  static const String kError = 'error';
  static const String kBytes = 'bytes';
  static const String kReturnType = 'returnType';
  static const String kReturnTypeBytes = 'bytes';
  static const String kReturnTypeFilePath = 'filePath';
  static const String kFilePath = 'filePath';
  static const String kScaleFactor = 'scaleFactor';
  static const String kJpegQuality = 'jpegQuality';

  /// Stitch all images in one operation
  static Map<String, dynamic> stitchInIsolate(Map<String, dynamic> params) {
    try {
      final returnType = params[kReturnType] as String;
      final String filePath = params[kFilePath] as String;
      final List<String> imagePaths = params[kImagePaths] as List<String>;
      final double scaleFactor = params[kScaleFactor] as double? ?? 0.3;
      final int jpegQuality = params[kJpegQuality] as int? ?? 80;

      List<cv.Mat> images = [];
      for (String path in imagePaths) {
        cv.Mat img = cv.imread(path);
        if (!img.isEmpty) {
          if (scaleFactor < 1.0) {
            int newWidth = (img.cols * scaleFactor).round();
            int newHeight = (img.rows * scaleFactor).round();
            cv.Mat resized = cv.resize(
              img,
              (newWidth, newHeight),
              interpolation: Interpolation.INTER_LINEAR,
            );
            img.dispose();
            images.add(resized);
          } else {
            images.add(img);
          }
        }
      }

      void disposeImages() {
        for (var img in images) {
          img.dispose();
        }
      }

      if (images.length < 2) {
        disposeImages();
        return {kSuccess: false, kError: 'Not enough valid images'};
      }

      // Stitch all images together in one operation
      final stitcher = cv.Stitcher.create(mode: cv.StitcherMode.PANORAMA);
      final (status, dst) = stitcher.stitch(cv.VecMat.fromList(images));

      void disposeDst() {
        dst.dispose();
      }

      if (status != cv.StitcherStatus.OK) {
        disposeImages();
        disposeDst();
        stitcher.dispose();
        return {kSuccess: false, kError: 'Stitching failed with status: $status'};
      }

      final result = _saveOrEncodeResult(dst, returnType, filePath, jpegQuality);
      
      disposeImages();
      disposeDst();
      stitcher.dispose();
      
      return result;
    } catch (e) {
      return {kSuccess: false, kError: e.toString()};
    }
  }

  static Map<String, dynamic> _saveOrEncodeResult(
    cv.Mat image,
    String returnType,
    String filePath,
    int jpegQuality,
  ) {
    if (returnType == kReturnTypeFilePath) {
      if (filePath.isEmpty) {
        return {kSuccess: false, kError: 'File path cannot be empty'};
      }

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final saveFilePath = '$filePath/spherical_panorama_$timestamp.jpeg';

      final params = cv.VecI32.fromList([cv.IMWRITE_JPEG_QUALITY, jpegQuality]);
      final saveStatus = cv.imwrite(saveFilePath, image, params: params);
      params.dispose();

      if (!saveStatus) {
        return {kSuccess: false, kError: 'Failed to save image'};
      }
      return {kSuccess: true, kFilePath: saveFilePath};
    }

    // Encode to bytes
    final encodeParams = cv.VecI32.fromList([cv.IMWRITE_JPEG_QUALITY, jpegQuality]);
    final (encodeStatus, bytes) = cv.imencode('.jpeg', image, params: encodeParams);
    encodeParams.dispose();

    if (!encodeStatus) {
      return {kSuccess: false, kError: 'Failed to encode image'};
    }

    return {kSuccess: true, kBytes: bytes};
  }
}