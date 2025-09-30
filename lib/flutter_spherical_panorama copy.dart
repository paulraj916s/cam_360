// // flutter_spherical_panorama.dart
// import 'dart:async';
// import 'dart:math';
// import 'dart:ui';

// import 'package:camera/camera.dart';
// import 'package:camerawesome/camerawesome_plugin.dart';
// import 'package:flutter/foundation.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter_panorama/enums/panorama_return_type.dart';
// import 'package:flutter_panorama/model/spherical_position.dart';
// import 'package:flutter_panorama/utils/panorama_isolate.dart';
// import 'package:flutter_spinkit/flutter_spinkit.dart';
// import 'package:path_provider/path_provider.dart';
// import 'package:sensors_plus/sensors_plus.dart';

// class SphericalPanoramaCreator extends StatefulWidget {
//   final int minimumImageCount;
//   final String? minimumImageErrorText;
//   final PanoramaReturnType returnType;
//   final String? saveDirectoryPath;
//   final Function(String errorMessage)? onError;
//   final Function(dynamic) onSuccess;
//   final VoidCallback? onAllPhotosSnapped;
//   final Widget? startWidget;
//   final Widget? stopWidget;
//   final Widget? loadingWidget;
//   final bool displayStatus;
//   final Color backgroundColor;
//   final Color loaderColor;
//   final String? loadingText;
//   final String? startText;
//   final bool enableBackgroundStitching;

//   const SphericalPanoramaCreator({
//     super.key,
//     this.minimumImageCount = 33,
//     this.minimumImageErrorText,
//     this.returnType = PanoramaReturnType.filePath,
//     this.saveDirectoryPath,
//     required this.onSuccess,
//     this.onAllPhotosSnapped,
//     this.onError,
//     this.startWidget,
//     this.stopWidget,
//     this.loadingWidget,
//     this.displayStatus = true,
//     this.backgroundColor = Colors.black,
//     this.loaderColor = Colors.white,
//     this.loadingText,
//     this.startText,
//     this.enableBackgroundStitching = true,
//   });

//   @override
//   State<SphericalPanoramaCreator> createState() => _SphericalPanoramaCreatorState();
// }

// class _SphericalPanoramaCreatorState extends State<SphericalPanoramaCreator>
//     with WidgetsBindingObserver {
//   PhotoCameraState? photoState;

//   // Spherical capture tracking
//   List<SphericalPosition> _positions = [];
//   int _currentPositionIndex = 0;
//   Map<int, List<XFile>> _rowPhotos = {0: [], 1: [], 2: [], 3: [], 4: []};
  
//   // Rotation tracking - using relative angles from start position
//   double _currentHorizontalAngle = 0.0;
//   double _currentVerticalAngle = 0.0;
//   double _initialHorizontalAngle = 0.0;
//   double _initialVerticalAngle = 0.0;
  
//   bool _takingPhoto = false;
//   bool _isPanoramaActive = false;
//   bool _isProcessing = false;
//   bool _showMinimumImagesError = false;
//   bool _isInPosition = false;

//   StreamSubscription<GyroscopeEvent>? _gyroscopeSubscription;
//   DateTime? _lastGyroEventTime;

//   // Background stitching
//   final Map<int, bool> _rowStitchingStatus = {};
//   final Map<int, dynamic> _stitchedRows = {};

//   @override
//   void initState() {
//     super.initState();
//     _positions = SphericalPosition.generatePositions();
//     WidgetsBinding.instance.addObserver(this);
//   }

//   SphericalPosition get _currentPosition => _positions[_currentPositionIndex];
//   int get _totalPhotos => _rowPhotos.values.fold(0, (sum, list) => sum + list.length);

//   _startPanorama() {
//     _rowPhotos = {0: [], 1: [], 2: [], 3: [], 4: []};
//     _currentPositionIndex = 0;
//     _currentHorizontalAngle = 0.0;
//     _currentVerticalAngle = 0.0;
//     _initialHorizontalAngle = 0.0;
//     _initialVerticalAngle = 0.0;
//     _lastGyroEventTime = null;
//     _rowStitchingStatus.clear();
//     _stitchedRows.clear();
    
//     setState(() {
//       _isPanoramaActive = true;
//       _showMinimumImagesError = false;
//     });

//     // Set up gyroscope listener
//     _gyroscopeSubscription = gyroscopeEventStream().listen((event) {
//       if (!_isPanoramaActive) return;

//       final now = DateTime.now();
//       if (_lastGyroEventTime != null) {
//         final duration = now.difference(_lastGyroEventTime!);
//         final seconds = duration.inMicroseconds / 1000000.0;

//         // Y-axis rotation (horizontal) - reversed for correct direction
//         final horizontalDelta = -event.y * seconds * (180.0 / pi);
//         _currentHorizontalAngle += horizontalDelta;

//         // X-axis rotation (vertical) - reversed for correct direction  
//         final verticalDelta = -event.x * seconds * (180.0 / pi);
//         _currentVerticalAngle += verticalDelta;

//         // Check if user is in correct position
//         _checkPosition();

//         setState(() {});
//       }
//       _lastGyroEventTime = now;
//     });
//   }

//   void _checkPosition() {
//     final targetH = _currentPosition.horizontalAngle;
//     final targetV = _currentPosition.verticalAngle;

//     // Calculate relative angles from initial position
//     final relativeH = _currentHorizontalAngle - _initialHorizontalAngle;
//     final relativeV = _currentVerticalAngle - _initialVerticalAngle;

//     final horizontalDiff = (relativeH - targetH).abs();
//     final verticalDiff = (relativeV - targetV).abs();

//     // Increased tolerance for easier capture: 10 degrees
//     final wasInPosition = _isInPosition;
//     _isInPosition = horizontalDiff < 10 && verticalDiff < 10;

//     // Auto-capture when in position for 0.5 seconds
//     if (_isInPosition && !wasInPosition && !_takingPhoto) {
//       Future.delayed(const Duration(milliseconds: 500), () {
//         if (_isInPosition && !_takingPhoto) {
//           _takePhoto();
//         }
//       });
//     }
//   }

//   _stopPanorama() async {
//     setState(() {
//       _isPanoramaActive = false;
//     });
//     _gyroscopeSubscription?.cancel();

//     if (_totalPhotos < widget.minimumImageCount) {
//       widget.onError?.call(widget.minimumImageErrorText ??
//           'Need at least ${widget.minimumImageCount} photos for a spherical panorama');
//       setState(() {
//         _showMinimumImagesError = true;
//       });
//       return;
//     }

//     widget.onAllPhotosSnapped?.call();

//     // Show loading
//     setState(() {
//       _isProcessing = true;
//     });

//     try {
//       await _finalStitching();
//     } catch (e) {
//       widget.onError?.call('Failed to create spherical panorama: ${e.toString()}');
//     } finally {
//       if (mounted) {
//         setState(() {
//           _isProcessing = false;
//         });
//       }
//     }
//   }

//   Future<void> _finalStitching() async {
//     // Prepare row images
//     List<List<String>> rowImages = [];
//     for (int i = 0; i < 5; i++) {
//       rowImages.add(_rowPhotos[i]!.map((photo) => photo.path).toList());
//     }

//     String saveFilePath = widget.saveDirectoryPath != null &&
//             widget.saveDirectoryPath!.isNotEmpty
//         ? widget.saveDirectoryPath!
//         : (await getApplicationDocumentsDirectory()).path;
    
//     if (saveFilePath.endsWith('/')) {
//       saveFilePath = saveFilePath.substring(0, saveFilePath.length - 1);
//     }

//     final isolateResult = await compute(PanoramaIsolate.stitchSphericalInIsolate, {
//       PanoramaIsolate.kReturnType:
//           widget.returnType == PanoramaReturnType.bytes
//               ? PanoramaIsolate.kReturnTypeBytes
//               : PanoramaIsolate.kReturnTypeFilePath,
//       PanoramaIsolate.kFilePath: saveFilePath,
//       PanoramaIsolate.kRowImages: rowImages,
//       PanoramaIsolate.kScaleFactor: 0.3,
//       PanoramaIsolate.kJpegQuality: 80,
//     });

//     if (!(isolateResult['success'] as bool)) {
//       widget.onError?.call('Panorama stitching failed: ${isolateResult['error']}');
//       return;
//     }

//     dynamic result;
//     if (widget.returnType == PanoramaReturnType.filePath) {
//       result = isolateResult[PanoramaIsolate.kFilePath] as String;
//     } else {
//       result = isolateResult[PanoramaIsolate.kBytes] as Uint8List;
//     }

//     if (mounted) {
//       widget.onSuccess(result);
//     }
//   }

//   Future<void> _backgroundStitchRow(int rowIndex) async {
//     if (!widget.enableBackgroundStitching) return;
//     if (_rowStitchingStatus[rowIndex] == true) return;
//     if (_rowPhotos[rowIndex]!.length < 2) return;

//     _rowStitchingStatus[rowIndex] = true;

//     try {
//       final rowPaths = _rowPhotos[rowIndex]!.map((photo) => photo.path).toList();
      
//       final isolateResult = await compute(PanoramaIsolate.stitchInIsolate, {
//         PanoramaIsolate.kReturnType: PanoramaIsolate.kReturnTypeBytes,
//         PanoramaIsolate.kFilePath: '',
//         PanoramaIsolate.kImagePaths: rowPaths,
//         PanoramaIsolate.kScaleFactor: 0.3,
//       });

//       if (isolateResult['success'] as bool) {
//         _stitchedRows[rowIndex] = isolateResult[PanoramaIsolate.kBytes];
//       }
//     } catch (e) {
//       print('Background stitching failed for row $rowIndex: $e');
//     }
//   }

//   _takePhoto() async {
//     if (_takingPhoto || photoState == null) return;

//     _takingPhoto = true;
//     try {
//       photoState!.takePhoto(
//         onPhoto: (captureRequest) => captureRequest.when(
//           single: (captureRequest) {
//             if (captureRequest.file != null) {
//               final file = captureRequest.file!;
//               final row = _currentPosition.row;
              
//               setState(() {
//                 _rowPhotos[row]!.add(file);
                
//                 // Move to next position
//                 if (_currentPositionIndex < _positions.length - 1) {
//                   _currentPositionIndex++;
//                   _isInPosition = false;
                  
//                   // Check if row is complete, start background stitching
//                   if (widget.enableBackgroundStitching) {
//                     final prevRow = _positions[_currentPositionIndex - 1].row;
//                     final currentRow = _currentPosition.row;
                    
//                     if (prevRow != currentRow) {
//                       _backgroundStitchRow(prevRow);
//                     }
//                   }
//                 } else {
//                   // All photos captured
//                   _stopPanorama();
//                 }
                
//                 if (_totalPhotos >= widget.minimumImageCount) {
//                   _showMinimumImagesError = false;
//                 }
//               });
//             }
//           },
//         ),
//       );
//     } catch (e) {
//       widget.onError?.call('Error taking photo: ${e.toString()}');
//     } finally {
//       _takingPhoto = false;
//     }
//   }

//   @override
//   void dispose() {
//     _gyroscopeSubscription?.cancel();
//     photoState?.dispose();
//     WidgetsBinding.instance.removeObserver(this);
//     super.dispose();
//   }

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: widget.backgroundColor,
//       body: SizedBox(
//         height: MediaQuery.sizeOf(context).height,
//         child: Stack(
//           alignment: Alignment.center,
//           children: [
//             CameraAwesomeBuilder.custom(
//               saveConfig: SaveConfig.photo(),
//               sensorConfig: SensorConfig.single(
//                 sensor: Sensor.type(SensorType.wideAngle),
//               ),
//               previewFit: CameraPreviewFit.cover,
//               onMediaCaptureEvent: (capture) {},
//               builder: (CameraState state, AnalysisPreview preview) {
//                 state.when(
//                   onPreparingCamera: (state) {
//                     return Center(
//                       child: widget.loadingWidget ??
//                           SpinKitThreeBounce(
//                             color: widget.loaderColor,
//                             size: 30,
//                           ),
//                     );
//                   },
//                   onPhotoMode: (state) {
//                     photoState = state;
//                   },
//                 );

//                 return Stack(
//                   children: [
//                     // Navigation guidance overlay
//                     if (_isPanoramaActive && !_isProcessing)
//                       _buildNavigationGuide(),

//                     // Status and controls
//                     Positioned(
//                       bottom: 0,
//                       left: 0,
//                       right: 0,
//                       child: Column(
//                         children: [
//                           if (_showMinimumImagesError)
//                             Padding(
//                               padding: const EdgeInsets.all(16),
//                               child: _textContainer(
//                                 widget.minimumImageErrorText ??
//                                     'Need at least ${widget.minimumImageCount} photos',
//                               ),
//                             ),

//                           if (widget.displayStatus)
//                             Padding(
//                               padding: const EdgeInsets.all(16),
//                               child: _textContainer(
//                                 _isProcessing
//                                     ? widget.loadingText ?? 'Creating spherical panorama...'
//                                     : _isPanoramaActive
//                                         ? '${_currentPosition.label}\n${_totalPhotos}/${_positions.length} photos\n${_isInPosition ? "✓ ALIGNED - Hold steady" : "Move phone to align circle"}'
//                                         : widget.startText ?? 'Press start to begin spherical panorama',
//                               ),
//                             ),

//                           // Start/Stop button
//                           Padding(
//                             padding: EdgeInsets.only(
//                               bottom: MediaQuery.paddingOf(context).bottom + 16,
//                             ),
//                             child: GestureDetector(
//                               onTap: _isProcessing
//                                   ? null
//                                   : _isPanoramaActive
//                                       ? _stopPanorama
//                                       : _startPanorama,
//                               child: _isProcessing
//                                   ? (widget.loadingWidget ??
//                                       SpinKitThreeBounce(
//                                         color: widget.loaderColor,
//                                         size: 30,
//                                       ))
//                                   : ClipRRect(
//                                       borderRadius: BorderRadius.circular(40),
//                                       child: BackdropFilter(
//                                         filter: ImageFilter.blur(
//                                           sigmaX: 20,
//                                           sigmaY: 20,
//                                         ),
//                                         child: Container(
//                                           width: 80,
//                                           height: 80,
//                                           decoration: ShapeDecoration(
//                                             shape: const CircleBorder(),
//                                             color: Colors.black.withAlpha((0.1 * 255).toInt()),
//                                           ),
//                                           child: Center(
//                                             child: AnimatedCrossFade(
//                                               firstChild: widget.stopWidget ??
//                                                   const Icon(
//                                                     Icons.stop_circle_rounded,
//                                                     size: 80,
//                                                     color: Colors.white,
//                                                   ),
//                                               secondChild: widget.startWidget ??
//                                                   const Icon(
//                                                     Icons.play_circle_fill_rounded,
//                                                     size: 80,
//                                                     color: Colors.white,
//                                                   ),
//                                               crossFadeState: _isPanoramaActive
//                                                   ? CrossFadeState.showFirst
//                                                   : CrossFadeState.showSecond,
//                                               duration: const Duration(milliseconds: 200),
//                                             ),
//                                           ),
//                                         ),
//                                       ),
//                                     ),
//                             ),
//                           ),
//                         ],
//                       ),
//                     ),
//                   ],
//                 );
//               },
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _buildNavigationGuide() {
//     final size = MediaQuery.sizeOf(context);
//     final centerX = size.width / 2;
//     final centerY = size.height / 2;

//     // Calculate relative angles from initial position
//     final relativeH = _currentHorizontalAngle - _initialHorizontalAngle;
//     final relativeV = _currentVerticalAngle - _initialVerticalAngle;

//     // Calculate target position on screen - CORRECTED
//     // Horizontal: positive angle = move right, negative = move left
//     final horizontalOffset = (_currentPosition.horizontalAngle - relativeH) * 4;
    
//     // Vertical: positive angle = look up (target higher), negative = look down (target lower)
//     final verticalOffset = (_currentPosition.verticalAngle - relativeV) * 4;

//     final targetX = (centerX + horizontalOffset).clamp(40.0, size.width - 40.0);
//     final targetY = (centerY + verticalOffset).clamp(80.0, size.height - 160.0);

//     // Calculate distance for color feedback
//     final distance = sqrt(pow(horizontalOffset, 2) + pow(verticalOffset, 2));
//     final isClose = distance < 40;
    
//     final targetColor = _isInPosition 
//         ? Colors.green 
//         : (isClose ? Colors.yellow : Colors.orange);

//     return Stack(
//       children: [
//         // Target indicator - bigger and more visible
//         Positioned(
//           left: targetX - 40,
//           top: targetY - 40,
//           child: AnimatedContainer(
//             duration: const Duration(milliseconds: 200),
//             width: 80,
//             height: 80,
//             decoration: BoxDecoration(
//               shape: BoxShape.circle,
//               border: Border.all(
//                 color: targetColor,
//                 width: _isInPosition ? 5 : 4,
//               ),
//               color: _isInPosition 
//                   ? Colors.green.withOpacity(0.2)
//                   : Colors.transparent,
//             ),
//             child: Center(
//               child: Icon(
//                 _isInPosition ? Icons.check_circle : Icons.circle_outlined,
//                 color: targetColor,
//                 size: 40,
//               ),
//             ),
//           ),
//         ),

//         // Center crosshair - always visible
//         Positioned(
//           left: centerX - 25,
//           top: centerY - 25,
//           child: Container(
//             width: 50,
//             height: 50,
//             decoration: BoxDecoration(
//               shape: BoxShape.circle,
//               border: Border.all(
//                 color: Colors.white.withOpacity(0.8),
//                 width: 3,
//               ),
//             ),
//             child: Center(
//               child: Container(
//                 width: 10,
//                 height: 10,
//                 decoration: BoxDecoration(
//                   shape: BoxShape.circle,
//                   color: Colors.white.withOpacity(0.8),
//                 ),
//               ),
//             ),
//           ),
//         ),

//         // Distance text
//         if (!_isInPosition)
//           Positioned(
//             left: centerX - 60,
//             bottom: 200,
//             child: _textContainer(
//               isClose 
//                   ? 'Almost there!' 
//                   : 'Align crosshair with circle',
//             ),
//           ),

//         // Progress grid visualization (top-left corner)
//         Positioned(
//           top: MediaQuery.paddingOf(context).top + 16,
//           left: 16,
//           child: ClipRRect(
//             borderRadius: BorderRadius.circular(8),
//             child: BackdropFilter(
//               filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
//               child: Container(
//                 padding: const EdgeInsets.all(8),
//                 decoration: BoxDecoration(
//                   color: Colors.black.withAlpha((0.3 * 255).toInt()),
//                   borderRadius: BorderRadius.circular(8),
//                 ),
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     _buildRowIndicator(0, 1, 'Top'),
//                     const SizedBox(height: 4),
//                     _buildRowIndicator(1, 9, 'Upper'),
//                     const SizedBox(height: 4),
//                     _buildRowIndicator(2, 13, 'Middle'),
//                     const SizedBox(height: 4),
//                     _buildRowIndicator(3, 9, 'Lower'),
//                     const SizedBox(height: 4),
//                     _buildRowIndicator(4, 1, 'Bottom'),
//                   ],
//                 ),
//               ),
//             ),
//           ),
//         ),
//       ],
//     );
//   }

//   Widget _buildRowIndicator(int row, int total, String label) {
//     final captured = _rowPhotos[row]!.length;
//     final isCurrentRow = _currentPosition.row == row;
//     return Row(
//       children: [
//         SizedBox(
//           width: 50,
//           child: Text(
//             label,
//             style: TextStyle(
//               color: isCurrentRow ? Colors.green : Colors.white,
//               fontSize: 12,
//               fontWeight: isCurrentRow ? FontWeight.bold : FontWeight.normal,
//             ),
//           ),
//         ),
//         const SizedBox(width: 8),
//         ...List.generate(
//           total,
//           (index) => Container(
//             width: 10,
//             height: 10,
//             margin: const EdgeInsets.only(right: 3),
//             decoration: BoxDecoration(
//               shape: BoxShape.circle,
//               color: index < captured
//                   ? Colors.green
//                   : (isCurrentRow && index == captured
//                       ? Colors.orange
//                       : Colors.white.withOpacity(0.3)),
//               border: Border.all(
//                 color: Colors.white.withOpacity(0.5),
//                 width: 1,
//               ),
//             ),
//           ),
//         ),
//       ],
//     );
//   }

//   Widget _textContainer(String text) => ClipRRect(
//         borderRadius: BorderRadius.circular(8),
//         child: BackdropFilter(
//           filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
//           child: Container(
//             padding: const EdgeInsets.all(12),
//             decoration: ShapeDecoration(
//               color: Colors.black.withAlpha((0.3 * 255).toInt()),
//               shape: RoundedRectangleBorder(
//                 borderRadius: BorderRadius.circular(8),
//               ),
//             ),
//             child: Text(
//               text,
//               style: const TextStyle(
//                 color: Colors.white,
//                 fontSize: 16,
//                 fontWeight: FontWeight.w500,
//               ),
//               textAlign: TextAlign.center,
//             ),
//           ),
//         ),
//       );
// }