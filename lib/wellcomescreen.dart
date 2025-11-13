import 'package:cabapp/signpage.dart';
import 'package:flutter/material.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  // Custom function for the smooth transition
  void _navigateToNextScreen(BuildContext context) {
    Navigator.of(context).push(
      PageRouteBuilder(
        // Duration controls the speed of the animation
        transitionDuration: const Duration(milliseconds: 600), 
        pageBuilder: (context, animation, secondaryAnimation) => 
            const CreateAccountScreen(),
        // The core transition effect (FadeTransition for smooth dissolve)
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: animation,
            child: child,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        // Background Image/Gradient for a visually impressive look
        decoration: const BoxDecoration(
          image: DecorationImage(
            // Use a placeholder or include a relevant asset image
            image: NetworkImage(
              'https://www.google.com/url?sa=i&url=https%3A%2F%2Fwww.freepnglogos.com%2Fpics%2Ftaxi&psig=AOvVaw3ldy0w4cWo5wfQwjJdDgJH&ust=1763056345416000&source=images&cd=vfe&opi=89978449&ved=0CBUQjRxqFwoTCPiMye2W7ZADFQAAAAAdAAAAABAL' // Example city night scene
            ),
            fit: BoxFit.cover,
            colorFilter: ColorFilter.mode(
              Colors.black54, // Dark overlay for better text contrast
              BlendMode.darken,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40.0, vertical: 80.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // --- Spacer to push content to the bottom ---
              const Spacer(flex: 3),

              // --- Impressive Quote Section ---
              const Text(
                'Your Journey Starts Now.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 38,
                  fontWeight: FontWeight.w900,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 15),
              const Text(
                'Tap to ride, wherever the road may lead. We handle the hustle, you enjoy the move.',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 18,
                ),
              ),
              const Spacer(flex: 1),

              // --- Get Started Button ---
              SizedBox(
                height: 60,
                child: ElevatedButton(
                  onPressed: () => _navigateToNextScreen(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.yellow[600], // Eye-catching primary color
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                    elevation: 5,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                      Text(
                        'Get Started',
                        style: TextStyle(
                          color: Colors.black,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(width: 10),
                      Icon(Icons.arrow_forward, color: Colors.black, size: 24),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}