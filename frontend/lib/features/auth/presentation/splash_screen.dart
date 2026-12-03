import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../core/widgets/apple/app_icon.dart';
import '../../../core/widgets/apple/glass.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Wallpaper(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIconMark(size: 96),
              SizedBox(height: 28),
              CupertinoActivityIndicator(radius: 12),
            ],
          ),
        ),
      ),
    );
  }
}
