// //panorama_isolate.dart
// import 'package:opencv_dart/opencv.dart';
// import 'package:opencv_dart/opencv.dart' as Interpolation;

// /// A utility class for stitching panoramas in an isolate.
// class PanoramaIsolate {
//   static const String kImagePaths = 'imagePaths';
//   static const String kSuccess = 'success';
//   static const String kError = 'error';
//   static const String kBytes = 'bytes';
//   static const String kReturnType = 'returnType';
//   static const String kReturnTypeBytes = 'bytes';
//   static const String kReturnTypeFilePath = 'filePath';
//   static const String kFilePath = 'filePath';
//   static const String kScaleFactor = 'scaleFactor';
//   static const String kJpegQuality = 'jpegQuality';
//   static const String kRowImages = 'rowImages'; // List of lists for row-by-row stitching

//   /// Stitch images row by row for spherical panorama
//   static Map<String, dynamic> stitchSphericalInIsolate(Map<String, dynamic> params) {
//     try {
//       final returnType = params[kReturnType] as String;
//       final String filePath = params[kFilePath] as String;
//       final List<List<String>> rowImages = (params[kRowImages] as List)
//           .map((row) => (row as List).cast<String>())
//           .toList();
//       final double scaleFactor = params[kScaleFactor] as double? ?? 0.3;
//       final int jpegQuality = params[kJpegQuality] as int? ?? 80;

//       List<Mat> stitchedRows = [];

//       // Stitch each row separately (parallel processing possible)
//       for (int i = 0; i < rowImages.length; i++) {
//         final rowPaths = rowImages[i];
        
//         if (rowPaths.isEmpty) continue;
        
//         // Single image row (top or bottom)
//         if (rowPaths.length == 1) {
//           Mat img = imread(rowPaths[0]);
//           if (!img.isEmpty) {
//             if (scaleFactor < 1.0) {
//               int newWidth = (img.cols * scaleFactor).round();
//               int newHeight = (img.rows * scaleFactor).round();
//               Mat resized = resize(
//                 img,
//                 (newWidth, newHeight),
//                 interpolation: Interpolation.INTER_LINEAR,
//               );
//               img.dispose();
//               stitchedRows.add(resized);
//             } else {
//               stitchedRows.add(img);
//             }
//           }
//           continue;
//         }

//         // Load and resize images for this row
//         List<Mat> images = [];
//         for (String path in rowPaths) {
//           Mat img = imread(path);
//           if (!img.isEmpty) {
//             if (scaleFactor < 1.0) {
//               int newWidth = (img.cols * scaleFactor).round();
//               int newHeight = (img.rows * scaleFactor).round();
//               Mat resized = resize(
//                 img,
//                 (newWidth, newHeight),
//                 interpolation: Interpolation.INTER_LINEAR,
//               );
//               img.dispose();
//               images.add(resized);
//             } else {
//               images.add(img);
//             }
//           }
//         }

//         if (images.length < 2) {
//           for (var img in images) img.dispose();
//           continue;
//         }

//         // Stitch this row
//         Stitcher stitcher = Stitcher.create(mode: StitcherMode.PANORAMA);
//         final (status, rowPanorama) = stitcher.stitch(images.cvd);

//         // Dispose loaded images
//         for (var img in images) img.dispose();

//         if (status == StitcherStatus.OK && !rowPanorama.isEmpty) {
//           stitchedRows.add(rowPanorama);
//         } else {
//           rowPanorama.dispose();
//         }
//       }

//       if (stitchedRows.isEmpty) {
//         return {kSuccess: false, kError: 'No rows could be stitched'};
//       }

//       // If only one row, return it
//       if (stitchedRows.length == 1) {
//         final result = _saveOrEncodeResult(
//           stitchedRows[0],
//           returnType,
//           filePath,
//           jpegQuality,
//         );
//         stitchedRows[0].dispose();
//         return result;
//       }

//       // Vertically stack all rows
//       Mat finalPanorama = _stackVertically(stitchedRows);
      
//       // Dispose row panoramas
//       for (var row in stitchedRows) row.dispose();

//       if (finalPanorama.isEmpty) {
//         finalPanorama.dispose();
//         return {kSuccess: false, kError: 'Failed to stack rows vertically'};
//       }

//       final result = _saveOrEncodeResult(
//         finalPanorama,
//         returnType,
//         filePath,
//         jpegQuality,
//       );
      
//       finalPanorama.dispose();
//       return result;
      
//     } catch (e) {
//       return {kSuccess: false, kError: e.toString()};
//     }
//   }

//   /// Stack multiple images vertically
//   static Mat _stackVertically(List<Mat> images) {
//     if (images.isEmpty) return Mat.empty();
//     if (images.length == 1) return images[0];

//     // Find maximum width
//     int maxWidth = images.map((img) => img.cols).reduce((a, b) => a > b ? a : b);

//     // Resize all images to same width
//     List<Mat> resizedImages = [];
//     for (var img in images) {
//       if (img.cols != maxWidth) {
//         double aspectRatio = img.rows / img.cols;
//         int newHeight = (maxWidth * aspectRatio).round();
//         Mat resized = resize(img, (maxWidth, newHeight));
//         resizedImages.add(resized);
//       } else {
//         resizedImages.add(img);
//       }
//     }

//     // Calculate total height
//     int totalHeight = resizedImages.fold(0, (sum, img) => sum + img.rows);

//     // Create empty result image
//     Mat result = Mat.zeros(totalHeight, maxWidth, images[0].type);

//     // Copy each image to result
//     int currentY = 0;
//     for (var img in resizedImages) {
//       final roi = result.region(Rect(0, currentY, img.cols, img.rows));
//       img.copyTo(roi);
//       currentY += img.rows;
//     }

//     return result;
//   }

//   static Map<String, dynamic> _saveOrEncodeResult(
//     Mat image,
//     String returnType,
//     String filePath,
//     int jpegQuality,
//   ) {
//     if (returnType == kReturnTypeFilePath) {
//       if (filePath.isEmpty) {
//         return {kSuccess: false, kError: 'File path cannot be empty'};
//       }

//       final timestamp = DateTime.now().millisecondsSinceEpoch;
//       final saveFilePath = '$filePath/spherical_panorama_$timestamp.jpeg';

//       final params = VecI32.fromList([IMWRITE_JPEG_QUALITY, jpegQuality]);
//       final saveStatus = imwrite(saveFilePath, image, params: params);
//       params.dispose();

//       if (!saveStatus) {
//         return {kSuccess: false, kError: 'Failed to save image'};
//       }
//       return {kSuccess: true, kFilePath: saveFilePath};
//     }

//     // Encode to bytes
//     final encodeParams = VecI32.fromList([IMWRITE_JPEG_QUALITY, jpegQuality]);
//     final (encodeStatus, bytes) = imencode('.jpeg', image, params: encodeParams);
//     encodeParams.dispose();

//     if (!encodeStatus) {
//       return {kSuccess: false, kError: 'Failed to encode image'};
//     }

//     return {kSuccess: true, kBytes: bytes};
//   }

//   /// Original method for backward compatibility
//   static Map<String, dynamic> stitchInIsolate(Map<String, dynamic> params) {
//     try {
//       final returnType = params[kReturnType] as String;
//       final String filePath = params[kFilePath] as String;
//       final List<String> imagePaths = params[kImagePaths] as List<String>;
//       final double scaleFactor = params[kScaleFactor] as double? ?? 0.3;
//       final int jpegQuality = params[kJpegQuality] as int? ?? 80;

//       List<Mat> images = [];
//       for (String path in imagePaths) {
//         Mat img = imread(path);
//         if (!img.isEmpty) {
//           if (scaleFactor < 1.0) {
//             int newWidth = (img.cols * scaleFactor).round();
//             int newHeight = (img.rows * scaleFactor).round();
//             Mat resized = resize(
//               img,
//               (newWidth, newHeight),
//               interpolation: Interpolation.INTER_LINEAR,
//             );
//             img.dispose();
//             images.add(resized);
//           } else {
//             images.add(img);
//           }
//         }
//       }

//       void disposeImages() {
//         for (var img in images) {
//           img.dispose();
//         }
//       }

//       if (images.length < 2) {
//         disposeImages();
//         return {kSuccess: false, kError: 'Not enough valid images'};
//       }

//       Stitcher stitcher = Stitcher.create(mode: StitcherMode.PANORAMA);
//       final (status, dst) = stitcher.stitch(images.cvd);

//       void disposeDst() {
//         dst.dispose();
//       }

//       if (status != StitcherStatus.OK) {
//         disposeImages();
//         disposeDst();
//         return {kSuccess: false, kError: 'Stitching failed with status: $status'};
//       }

//       final result = _saveOrEncodeResult(dst, returnType, filePath, jpegQuality);
      
//       disposeImages();
//       disposeDst();
      
//       return result;
//     } catch (e) {
//       return {kSuccess: false, kError: e.toString()};
//     }
//   }
// }