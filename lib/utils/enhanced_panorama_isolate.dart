// // enhanced_panorama_isolate.dart
// import 'dart:math';
// import 'dart:typed_data';
// import 'package:opencv_dart/opencv_dart.dart';

// /// Enhanced utility class for creating spherical panoramas from row-based captures
// class SphericalPanoramaStitcher {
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
//   static const String kRowImages = 'rowImages';
//   static const String kOutputWidth = 'outputWidth';
//   static const String kOutputHeight = 'outputHeight';

//   /// Create a complete spherical panorama from the 33-photo capture pattern
//   static Map<String, dynamic> createSphericalPanorama(Map<String, dynamic> params) {
//     try {
//       final returnType = params[kReturnType] as String;
//       final String filePath = params[kFilePath] as String;
//       final List<List<String>> rowImages = (params[kRowImages] as List)
//           .map((row) => (row as List).cast<String>())
//           .toList();
//       final double scaleFactor = params[kScaleFactor] as double? ?? 0.5;
//       final int jpegQuality = params[kJpegQuality] as int? ?? 85;
//       final int outputWidth = params[kOutputWidth] as int? ?? 4096;
//       final int outputHeight = params[kOutputHeight] as int? ?? 2048;

//       // Create equirectangular projection canvas
//       Mat equirectangular = Mat.zeros(outputHeight, outputWidth, MatType.CV_8UC3);

//       // Process each row and map to equirectangular projection
//       for (int rowIndex = 0; rowIndex < rowImages.length; rowIndex++) {
//         final rowPaths = rowImages[rowIndex];
//         if (rowPaths.isEmpty) continue;

//         // Calculate the vertical position for this row in equirectangular space
//         double verticalAngle = _getVerticalAngleForRow(rowIndex);
//         int equirectY = _verticalAngleToEquirectY(verticalAngle, outputHeight);

//         if (rowPaths.length == 1) {
//           // Single image (top or bottom) - place at center horizontally
//           _placeSingleImage(equirectangular, rowPaths[0], equirectY, outputWidth, scaleFactor);
//         } else {
//           // Multiple images in row - distribute horizontally
//           _placeRowImages(equirectangular, rowPaths, rowIndex, equirectY, outputWidth, outputHeight, scaleFactor);
//         }
//       }

//       // Apply spherical blending and seam correction
//       _applySphericalCorrections(equirectangular);

//       final result = _saveOrEncodeResult(
//         equirectangular,
//         returnType,
//         filePath,
//         jpegQuality,
//       );
      
//       equirectangular.dispose();
//       return result;
      
//     } catch (e) {
//       return {kSuccess: false, kError: e.toString()};
//     }
//   }

//   /// Get vertical angle for each row (in degrees)
//   static double _getVerticalAngleForRow(int rowIndex) {
//     switch (rowIndex) {
//       case 0: return 60.0;   // Top
//       case 1: return 30.0;   // Upper
//       case 2: return 0.0;    // Middle (horizon)
//       case 3: return -30.0;  // Lower
//       case 4: return -60.0;  // Bottom
//       default: return 0.0;
//     }
//   }

//   /// Convert vertical angle to Y coordinate in equirectangular projection
//   static int _verticalAngleToEquirectY(double angleInDegrees, int height) {
//     // Convert angle to radians and map to [0, height)
//     double angleRad = angleInDegrees * pi / 180.0;
//     double normalizedY = (angleRad + pi/2) / pi; // Map [-π/2, π/2] to [0, 1]
//     return (normalizedY * height).round().clamp(0, height - 1);
//   }

//   /// Convert horizontal angle to X coordinate in equirectangular projection
//   static int _horizontalAngleToEquirectX(double angleInDegrees, int width) {
//     // Normalize angle to [0, 360) and map to [0, width)
//     double normalizedAngle = angleInDegrees % 360.0;
//     if (normalizedAngle < 0) normalizedAngle += 360.0;
//     return ((normalizedAngle / 360.0) * width).round() % width;
//   }

//   /// Place a single image (top or bottom row)
//   static void _placeSingleImage(Mat canvas, String imagePath, int centerY, int canvasWidth, double scaleFactor) {
//     Mat img = imread(imagePath);
//     if (img.isEmpty) {
//       img.dispose();
//       return;
//     }

//     // Resize if needed
//     if (scaleFactor < 1.0) {
//       int newWidth = (img.cols * scaleFactor).round();
//       int newHeight = (img.rows * scaleFactor).round();
//       Size newSize = Size(newWidth, newHeight);
//       Mat resized = resize(img, newSize as (int, int));
//       img.dispose();
//       img = resized;
//     }

//     // Calculate placement
//     int imgWidth = (canvasWidth * 0.3).round(); // Use 30% of canvas width
//     int imgHeight = (img.rows * imgWidth / img.cols).round();
    
//     // Resize to fit
//     Size fitSize = Size(imgWidth, imgHeight);
//     Mat fitted = resize(img, fitSize as (int, int));
//     img.dispose();

//     // Place at center horizontally
//     int startX = (canvasWidth - imgWidth) ~/ 2;
//     int startY = (centerY - imgHeight ~/ 2).clamp(0, canvas.rows - imgHeight);

//     // Copy to canvas
//     Rect roi = Rect(startX, startY, fitted.cols, fitted.rows);
//     Mat canvasRoi = canvas.region(roi);
//     fitted.copyTo(canvasRoi);
//     fitted.dispose();
//   }

//   /// Place multiple images in a row with proper horizontal distribution
//   static void _placeRowImages(Mat canvas, List<String> imagePaths, int rowIndex, 
//                              int centerY, int canvasWidth, int canvasHeight, double scaleFactor) {
    
//     List<Mat> images = [];
    
//     // Load and resize images
//     for (String path in imagePaths) {
//       Mat img = imread(path);
//       if (!img.isEmpty) {
//         if (scaleFactor < 1.0) {
//           int newWidth = (img.cols * scaleFactor).round();
//           int newHeight = (img.rows * scaleFactor).round();
//           Size newSize = Size(newWidth, newHeight);
//           Mat resized = resize(img, newSize as (int, int));
//           img.dispose();
//           images.add(resized);
//         } else {
//           images.add(img);
//         }
//       }
//     }

//     if (images.isEmpty) return;

//     // Calculate horizontal angles for this row
//     List<double> horizontalAngles = _getHorizontalAnglesForRow(rowIndex, images.length);
    
//     // Calculate image dimensions based on row
//     int imgHeight = (canvasHeight * 0.15).round(); // 15% of canvas height per row
    
//     for (int i = 0; i < images.length && i < horizontalAngles.length; i++) {
//       Mat img = images[i];
//       double angle = horizontalAngles[i];
      
//       // Maintain aspect ratio
//       int imgWidth = (img.cols * imgHeight / img.rows).round();
//       Size fitSize = Size(imgWidth, imgHeight);
//       Mat fitted = resize(img, fitSize as (int, int));
      
//       // Calculate position
//       int x = _horizontalAngleToEquirectX(angle, canvasWidth);
//       int y = (centerY - imgHeight ~/ 2).clamp(0, canvas.rows - imgHeight);
      
//       // Handle wrapping around edges
//       if (x + imgWidth > canvasWidth) {
//         // Split image across the seam
//         int firstPartWidth = canvasWidth - x;
//         int secondPartWidth = imgWidth - firstPartWidth;
        
//         // First part
//         Rect firstPartRect = Rect(0, 0, firstPartWidth, imgHeight);
//         Mat firstPart = fitted.region(firstPartRect);
//         Rect firstRoiRect = Rect(x, y, firstPartWidth, imgHeight);
//         Mat firstRoi = canvas.region(firstRoiRect);
//         firstPart.copyTo(firstRoi);
        
//         // Second part (wrapped to beginning)
//         if (secondPartWidth > 0) {
//           Rect secondPartRect = Rect(firstPartWidth, 0, secondPartWidth, imgHeight);
//           Mat secondPart = fitted.region(secondPartRect);
//           Rect secondRoiRect = Rect(0, y, secondPartWidth, imgHeight);
//           Mat secondRoi = canvas.region(secondRoiRect);
//           secondPart.copyTo(secondRoi);
//         }
//       } else {
//         // Normal placement
//         Rect roiRect = Rect(x, y, fitted.cols, fitted.rows);
//         Mat roi = canvas.region(roiRect);
//         fitted.copyTo(roi);
//       }
      
//       fitted.dispose();
//     }

//     // Dispose loaded images
//     for (var img in images) img.dispose();
//   }

//   /// Get horizontal angles for images in a specific row
//   static List<double> _getHorizontalAnglesForRow(int rowIndex, int imageCount) {
//     List<double> angles = [];
    
//     switch (rowIndex) {
//       case 0: // Top row (1 image)
//         angles = [0.0];
//         break;
//       case 1: // Upper row (9 images)
//         for (int i = 0; i < imageCount; i++) {
//           angles.add(i * 40.0);
//         }
//         break;
//       case 2: // Middle row (13 images)
//         for (int i = 0; i < imageCount; i++) {
//           angles.add(i * (360.0 / imageCount));
//         }
//         break;
//       case 3: // Lower row (9 images)
//         for (int i = 0; i < imageCount; i++) {
//           angles.add(i * 40.0);
//         }
//         break;
//       case 4: // Bottom row (1 image)
//         angles = [0.0];
//         break;
//     }
    
//     return angles;
//   }

//   /// Apply spherical corrections and blending
//   static void _applySphericalCorrections(Mat equirectangular) {
//     // Apply Gaussian blur to reduce seams
//     Size kernelSize = Size(5, 5);
//     Mat blurred = gaussianBlur(equirectangular, kernelSize as (int, int), 1.0, sigmaY: 1.0);
    
//     // Blend with original for subtle smoothing
//     addWeighted(equirectangular, 0.7, blurred, 0.3, 0.0, dst: equirectangular);
//     blurred.dispose();
    
//     // Apply histogram equalization for better exposure balance
//     Mat lab = cvtColor(equirectangular, COLOR_BGR2Lab);
    
//     VecMat channels = split(lab);
//     List<Mat> channelList = [for (int i = 0; i < channels.length; i++) channels[i]];
    
//     if (channelList.isNotEmpty) {
//       Mat equalizedL = equalizeHist(channelList[0]); // Equalize L channel
//       channelList[0].dispose();
//       channelList[0] = equalizedL;
      
//       VecMat newChannels = VecMat.fromList(channelList);
//       Mat mergedLab = merge(newChannels);
//       Mat finalBgr = cvtColor(mergedLab, COLOR_Lab2BGR);
//       finalBgr.copyTo(equirectangular);
      
//       // Cleanup
//       mergedLab.dispose();
//       finalBgr.dispose();
//     }
    
//     // Dispose temporary matrices
//     lab.dispose();
//     for (var channel in channelList) channel.dispose();
//   }

//   /// Save or encode the final result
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
//       final saveFilePath = '$filePath/spherical_panorama_$timestamp.jpg';

//       VecI32 params = VecI32.fromList([IMWRITE_JPEG_QUALITY, jpegQuality]);
//       bool saveStatus = imwrite(saveFilePath, image, params: params);
//       params.dispose();

//       if (!saveStatus) {
//         return {kSuccess: false, kError: 'Failed to save spherical panorama'};
//       }
//       return {kSuccess: true, kFilePath: saveFilePath};
//     }

//     // Encode to bytes
//     VecI32 encodeParams = VecI32.fromList([IMWRITE_JPEG_QUALITY, jpegQuality]);
//     (bool, Uint8List) encodeResult = imencode('.jpg', image, params: encodeParams);
//     encodeParams.dispose();

//     if (!encodeResult.$1) {
//       return {kSuccess: false, kError: 'Failed to encode spherical panorama'};
//     }

//     return {kSuccess: true, kBytes: encodeResult.$2};
//   }

//   /// Alternative method using traditional stitching approach
//   static Map<String, dynamic> stitchTraditionalSpherical(Map<String, dynamic> params) {
//     try {
//       final returnType = params[kReturnType] as String;
//       final String filePath = params[kFilePath] as String;
//       final List<List<String>> rowImages = (params[kRowImages] as List)
//           .map((row) => (row as List).cast<String>())
//           .toList();
//       final double scaleFactor = params[kScaleFactor] as double? ?? 0.3;
//       final int jpegQuality = params[kJpegQuality] as int? ?? 80;

//       // First, stitch each row separately
//       List<Mat> stitchedRows = [];
      
//       for (int i = 0; i < rowImages.length; i++) {
//         final rowPaths = rowImages[i];
        
//         if (rowPaths.isEmpty) continue;
        
//         if (rowPaths.length == 1) {
//           // Single image row
//           Mat img = imread(rowPaths[0]);
//           if (!img.isEmpty) {
//             if (scaleFactor < 1.0) {
//               int newWidth = (img.cols * scaleFactor).round();
//               int newHeight = (img.rows * scaleFactor).round();
//               Size newSize = Size(newWidth, newHeight);
//               Mat resized = resize(img, newSize as (int, int));
//               img.dispose();
//               stitchedRows.add(resized);
//             } else {
//               stitchedRows.add(img);
//             }
//           }
//           continue;
//         }

//         // Stitch multiple images in row
//         List<Mat> images = [];
//         for (String path in rowPaths) {
//           Mat img = imread(path);
//           if (!img.isEmpty) {
//             if (scaleFactor < 1.0) {
//               int newWidth = (img.cols * scaleFactor).round();
//               int newHeight = (img.rows * scaleFactor).round();
//               Size newSize = Size(newWidth, newHeight);
//               Mat resized = resize(img, newSize as (int, int));
//               img.dispose();
//               images.add(resized);
//             } else {
//               images.add(img);
//             }
//           }
//         }

//         if (images.length >= 2) {
//           Stitcher stitcher = Stitcher.create(mode: StitcherMode.PANORAMA);
//           VecMat imageVec = VecMat.fromList(images);
//           (StitcherStatus, Mat) stitchResult = stitcher.stitch(imageVec);

//           if (stitchResult.$1 == StitcherStatus.OK && !stitchResult.$2.isEmpty) {
//             stitchedRows.add(stitchResult.$2);
//           } else {
//             stitchResult.$2.dispose();
//           }
//         } else if (images.length == 1) {
//           stitchedRows.add(images[0]);
//         }

//         // Dispose loaded images (except those added to stitchedRows)
//         for (var img in images) {
//           if (!stitchedRows.contains(img)) {
//             img.dispose();
//           }
//         }
//       }

//       if (stitchedRows.isEmpty) {
//         return {kSuccess: false, kError: 'No rows could be processed'};
//       }

//       // If only one row, return it
//       if (stitchedRows.length == 1) {
//         final result = _saveOrEncodeResult(stitchedRows[0], returnType, filePath, jpegQuality);
//         stitchedRows[0].dispose();
//         return result;
//       }

//       // Stack all rows vertically to create the spherical panorama
//       Mat finalPanorama = _stackVerticallyWithAlignment(stitchedRows);
      
//       // Dispose row panoramas
//       for (var row in stitchedRows) row.dispose();

//       if (finalPanorama.isEmpty) {
//         finalPanorama.dispose();
//         return {kSuccess: false, kError: 'Failed to create final spherical panorama'};
//       }

//       final result = _saveOrEncodeResult(finalPanorama, returnType, filePath, jpegQuality);
//       finalPanorama.dispose();
//       return result;
      
//     } catch (e) {
//       return {kSuccess: false, kError: e.toString()};
//     }
//   }

//   /// Stack images vertically with better alignment for spherical panorama
//   static Mat _stackVerticallyWithAlignment(List<Mat> images) {
//     if (images.isEmpty) return Mat.empty();
//     if (images.length == 1) return images[0];

//     // Find maximum width and calculate scaling
//     int maxWidth = images.map((img) => img.cols).reduce((a, b) => a > b ? a : b);
    
//     // For spherical panorama, we want the middle row to define the width
//     // and scale other rows proportionally
//     int referenceWidth = maxWidth;
//     if (images.length >= 3) {
//       // Use middle row as reference
//       referenceWidth = images[images.length ~/ 2].cols;
//     }

//     // Resize all images to reference width maintaining aspect ratio
//     List<Mat> alignedImages = [];
//     for (var img in images) {
//       if (img.cols != referenceWidth) {
//         double aspectRatio = img.rows.toDouble() / img.cols.toDouble();
//         int newHeight = (referenceWidth * aspectRatio).round();
//         Size newSize = Size(referenceWidth, newHeight);
//         Mat resized = resize(img, newSize as (int, int));
//         alignedImages.add(resized);
//       } else {
//         alignedImages.add(img);
//       }
//     }

//     // Calculate total height
//     int totalHeight = alignedImages.fold(0, (sum, img) => sum + img.rows);

//     // Create result image
//     Mat result = Mat.zeros(totalHeight, referenceWidth, images[0].type);

//     // Copy each image to result with vertical alignment
//     int currentY = 0;
//     for (var img in alignedImages) {
//       Rect roiRect = Rect(0, currentY, img.cols, img.rows);
//       Mat roi = result.region(roiRect);
//       img.copyTo(roi);
//       currentY += img.rows;
//     }

//     // Dispose aligned images (except originals)
//     for (int i = 0; i < alignedImages.length; i++) {
//       if (alignedImages[i] != images[i]) {
//         alignedImages[i].dispose();
//       }
//     }

//     return result;
//   }
// }