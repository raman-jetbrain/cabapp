import 'package:flutter/material.dart';

// Assuming the main function and MyApp widget are defined elsewhere
// For this example, we'll focus only on the screen widget.

class TripCompletedScreen extends StatelessWidget {
  const TripCompletedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: <Widget>[
          // --- 1. Top Section (Map or Hero Image) ---
          // This top section visually seems to be part of the app bar area or a header.
          // In the provided design, it's quite minimal, mostly occupied by the driver/car image and "You've arrived".
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: MediaQuery.of(context).size.height * 0.3, // About 30% of screen height
            child: Container(
              color: Colors.white, // The background color of this section
              child: Stack(
                children: [
                  // "You've arrived!" text
                  const Positioned(
                    top: 60, // Adjusted for typical status bar/notch height
                    left: 20,
                    child: Text(
                      "You've arrived!",
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  // "Make sure your belongings..." text
                  const Positioned(
                    top: 95,
                    left: 20,
                    right: 60, // Give space for the close button
                    child: Text(
                      "Make sure your belongings are not left behind 😉",
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey,
                      ),
                    ),
                  ),
                  // Close button (X icon)
                  Positioned(
                    top: 50,
                    right: 20,
                    child: IconButton(
                      icon: const Icon(Icons.close, color: Colors.grey),
                      onPressed: () {
                        // Handle closing the screen
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),

          // --- 2. Main Content Card ---
          Positioned(
            top: MediaQuery.of(context).size.height * 0.22, // Overlap the top section slightly
            left: 20,
            right: 20,
            bottom: 0, // Let it fill remaining space
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 20,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Driver/Car Info
                  Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: _buildDriverCompletedInfo(),
                  ),
                  const Divider(indent: 20, endIndent: 20),
                  
                  // Trip Details (Date, How was your trip)
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const SizedBox(height: 15),
                          _buildTripInfoRow('Trip completed', 'Monday, 22 May 2023'),
                          const SizedBox(height: 25),
                          
                          // How was your trip? Rating section
                          const Text(
                            'How was your trip?',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            '(Give 1 to five stars about your trip)',
                            style: TextStyle(color: Colors.grey[600], fontSize: 14),
                          ),
                          const SizedBox(height: 10),
                          _buildStarRating(),
                          const SizedBox(height: 25),

                          // Trip Details (Pickup/Dropoff)
                          const Text(
                            'Trip Details',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 10),
                          _buildLocationDetail(
                            icon: Icons.circle, 
                            color: Colors.green,
                            title: 'Pickup Location',
                            subtitle: 'Arfajaga University',
                          ),
                          const SizedBox(height: 15),
                          _buildLocationDetail(
                            icon: Icons.location_on, 
                            color: Colors.red,
                            title: 'Destination',
                            subtitle: 'Aloha Calla, 43524 Marisson Hotel',
                          ),
                          const SizedBox(height: 25),
                          
                          // Payment Document
                          const Text(
                            'Payment Document',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 10),
                          _buildPaymentDocumentRow(),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),

                  // Bottom Buttons
                  _buildBottomButtons(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- Widget Builders for Reusable Components ---

  Widget _buildDriverCompletedInfo() {
    return Row(
      children: [
        // Driver Image/Avatar Placeholder
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: Colors.blue[100],
            borderRadius: BorderRadius.circular(15),
            image: const DecorationImage(
              image: AssetImage('assets/driver_photo.png'), // Replace with actual driver image
              fit: BoxFit.cover,
            ),
          ),
          child: const Icon(Icons.person, color: Colors.blue, size: 40), // Fallback icon
        ),
        const SizedBox(width: 15),
        // Driver Name and Car Details
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Handoko Mulyono',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              Text(
                'Toyota MB-V • White',
                style: TextStyle(color: Colors.grey[600], fontSize: 14),
              ),
              Row(
                children: const [
                  Icon(Icons.star, color: Colors.amber, size: 16),
                  SizedBox(width: 4),
                  Text('4.9 (420 reviews)', style: TextStyle(fontSize: 14, color: Colors.grey)),
                ],
              ),
            ],
          ),
        ),
        // Car Image Placeholder
        Container(
          width: 80,
          height: 60,
          decoration: BoxDecoration(
            color: Colors.grey[200],
            borderRadius: BorderRadius.circular(15),
            image: const DecorationImage(
              image: AssetImage('assets/car_image.png'), // Replace with actual car image
              fit: BoxFit.cover,
            ),
          ),
          child: const Icon(Icons.directions_car, size: 40, color: Colors.blueGrey), // Fallback icon
        ),
      ],
    );
  }

  Widget _buildTripInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 16, color: Colors.grey[700]),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _buildStarRating() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(5, (index) {
        return Icon(
          Icons.star,
          color: index < 4 ? Colors.amber : Colors.grey[300], // Example: 4 stars out of 5
          size: 40,
        );
      }),
    );
  }

  Widget _buildLocationDetail({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 15),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(color: Colors.grey[600], fontSize: 14),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPaymentDocumentRow() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 15),
      decoration: BoxDecoration(
        color: Colors.blue[50], // Light blue background
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: const [
              Icon(Icons.receipt_long, color: Colors.blue),
              SizedBox(width: 10),
              Text(
                'Trip Details',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.blue),
              ),
            ],
          ),
          const Text(
            '+ IDR323.500', // Example value
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.blue),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomButtons() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 15, 20, 40), // Padding for bottom (safe area)
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 15,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Row(
        children: [
          // Back to Home Button (Outlined)
          Expanded(
            child: OutlinedButton(
              onPressed: () {
                // Navigate back to home
              },
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 15),
                side: const BorderSide(color: Colors.grey),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
              ),
              child: const Text(
                'Back to home',
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
            ),
          ),
          const SizedBox(width: 15),
          // Download Bill Button (Filled)
          Expanded(
            child: ElevatedButton(
              onPressed: () {
                // Download bill action
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue[800], // Dark Blue from the design
                minimumSize: const Size(double.infinity, 55),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
                elevation: 0,
              ),
              child: const Text(
                'Download Bill',
                style: TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}