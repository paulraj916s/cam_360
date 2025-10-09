import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_panorama/enums/panorama_return_type.dart';
import 'package:flutter_panorama/flutter_panorama.dart';
import 'package:flutter_panorama/flutter_spherical_panorama.dart';

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Panorama Example',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const PanoramaExample(),
    );
  }
}

class PanoramaExample extends StatefulWidget {
  const PanoramaExample({super.key});

  @override
  State<PanoramaExample> createState() => _PanoramaExampleState();
}

class _PanoramaExampleState extends State<PanoramaExample> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Panorama Creator'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: SphericalPanoramaCreator(
      minimumImageCount: 33,
      returnType: PanoramaReturnType.filePath,
      displayStatus: true,
      backgroundColor: Colors.black,
      saveDirectoryPath: "/storage/emulated/0/DCIM/PhotosEditor",
      // enableBackgroundStitching: true, // Enable background processing
      loadingText: 'Creating your spherical panorama...',
      startText: 'Tap to start 360° spherical capture',
      minimumImageErrorText: 'Please capture all 33 photos for complete sphere',
      onError: (error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $error'),
            backgroundColor: Colors.red,
          ),
        );
      },
      onSuccess: (panoramaPath) {
        // Navigate to viewer or display result
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => PanoramaResultScreen(
              filePath: panoramaPath,
            ),
          ),
        );
      },
      onAllPhotosSnapped: () {
        // Optional: Pop the camera screen while processing
        // Navigator.of(context).pop();
      },
    )  
    );
  }
}



class PanoramaResultScreen extends StatelessWidget {
  final String filePath;

  const PanoramaResultScreen({super.key, required this.filePath});

  @override
  Widget build(BuildContext context) {
    // Force landscape orientation when entering this screen
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeRight,
      DeviceOrientation.landscapeLeft,
    ]);

    return WillPopScope(
      onWillPop: () async {
        // Reset to allow all orientations when leaving this screen
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
          DeviceOrientation.landscapeRight,
          DeviceOrientation.landscapeLeft,
        ]);
        return true;
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Spherical Panorama')),
        body: Center(
          child: Image.file(File(filePath)),
        ),
      ),
    );
  }
}