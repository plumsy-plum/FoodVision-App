import 'dart:io';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:google_fonts/google_fonts.dart';

import '../modals/Food.dart';

class AddFoodDialog extends StatefulWidget {
  const AddFoodDialog({super.key});

  @override
  _AddFoodDialogState createState() => _AddFoodDialogState();
}

class _AddFoodDialogState extends State<AddFoodDialog> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController foodNameController = TextEditingController();
  final TextEditingController caloriesController = TextEditingController();
  final TextEditingController proteinController = TextEditingController();
  final TextEditingController fatController = TextEditingController();
  final TextEditingController foodWeightController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController();
  final TextEditingController carbsController = TextEditingController();


  File? _imageFile;
  final ImagePicker _picker = ImagePicker();
  bool _isUploading = false;
  bool _isAiProcessing = false;

  Future<void> _pickImage() async {
    final pickedFile = await _picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
      });
    }
  }

  Future<void> _scanFoodWithAI() async {
    try {
      setState(() {
        _isAiProcessing = true;
      });

      // Capture image from camera
      final pickedFile = await _picker.pickImage(source: ImageSource.camera, imageQuality: 85);
      if (pickedFile == null) return;

      setState(() {
        _imageFile = File(pickedFile.path);
      });

      final bytes = await pickedFile.readAsBytes();

      // Initialize Gemini Model
      final model = GenerativeModel(
        model: 'gemini-1.5-flash',
        apiKey: 'AIzaSyAPdlO0uCcK3UUELBxesjyHG_SqvQPraRg', // Hardcoded for demo
      );

      // Create multimodal content (Text + Image)
      final content = [
        Content.multi([
          TextPart('Identify the food in this image and return only a JSON object with keys: foodName, calories (int), protein (double), fat (double), carbs (double), and foodWeight (double)'),
          DataPart('image/jpeg', bytes),
        ])
      ];

      // Generate response
      final response = await model.generateContent(content);
      final aiText = response.text ?? '';

      // Clean the response (remove markdown if present)
      final start = aiText.indexOf('{');
      final end = aiText.lastIndexOf('}');
      
      if (start != -1 && end != -1 && end > start) {
        final jsonString = aiText.substring(start, end + 1);
        final Map<String, dynamic> data = jsonDecode(jsonString);

        // Update controllers with AI data
        setState(() {
          foodNameController.text = (data['foodName'] ?? '').toString();
          caloriesController.text = (data['calories'] ?? '0').toString();
          proteinController.text = (data['protein'] ?? '0.0').toString();
          fatController.text = (data['fat'] ?? '0.0').toString();
          carbsController.text = (data['carbs'] ?? '0.0').toString();
          foodWeightController.text = (data['foodWeight'] ?? '100.0').toString();
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('AI Scan successful!'))
        );
      } else {
        throw Exception('AI did not return a valid data format.');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('AI scan failed: $e'))
      );
    } finally {
      setState(() {
        _isAiProcessing = false;
      });
    }
  }

  Future<String> _uploadImage(File image) async {
    final storageRef = FirebaseStorage.instance.ref();
    final imageRef = storageRef.child('food_images/${DateTime.now().millisecondsSinceEpoch}.jpg');
    final uploadTask = imageRef.putFile(image);
    final snapshot = await uploadTask;
    return await snapshot.ref.getDownloadURL();
  }

  Future<void> _handleAddFood() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isUploading = true;
      });

      String? imageUrl;
      if (_imageFile != null) {
        imageUrl = await _uploadImage(_imageFile!);
      }

      final food = Food(
        foodName: foodNameController.text,
        calories: int.parse(caloriesController.text),
        protein: double.parse(proteinController.text),
        fat: double.parse(fatController.text),
        foodWeight: double.parse(foodWeightController.text),
        description: descriptionController.text,
        imageUrl: imageUrl,
        carbs: double.parse(carbsController.text),
      );

      await FirebaseFirestore.instance.collection('Food').add(food.toMap());

      setState(() {
        _isUploading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Food added successfully!')),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      backgroundColor: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.blue.shade300, Colors.teal.shade400],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(height: 10),
                Text(
                  'Add Food Item',
                  style: GoogleFonts.poppins(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: _pickImage,
                        child: Container(
                          height: 180,
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(10),
                            image: _imageFile != null
                                ? DecorationImage(
                                    image: FileImage(_imageFile!),
                                    fit: BoxFit.cover,
                                  )
                                : null,
                          ),
                          child: _imageFile == null
                              ? Center(
                                  child: Icon(Icons.camera_alt,
                                      size: 50, color: Colors.grey[800]),
                                )
                              : null,
                        ),
                      ),
                    ),
                    SizedBox(width: 12),
                    Column(
                      children: [
                        _isAiProcessing
                            ? Container(
                                height: 48,
                                width: 48,
                                padding: EdgeInsets.all(8),
                                child: CircularProgressIndicator(),
                              )
                            : IconButton(
                                onPressed: _scanFoodWithAI,
                                icon: Icon(Icons.smart_toy),
                                color: Colors.white,
                                iconSize: 32,
                                tooltip: 'AI Scan',
                              ),
                        SizedBox(height: 6),
                        Text(
                          'AI Scan',
                          style: GoogleFonts.poppins(color: Colors.white70, fontSize: 12),
                        )
                      ],
                    )
                  ],
                ),
                SizedBox(height: 20),
                _buildTextField(
                  controller: foodNameController,
                  labelText: 'Food Name',
                  icon: Icons.fastfood,
                ),
                SizedBox(height: 20),
                _buildTextField(
                  controller: descriptionController,
                  labelText: 'Food Description',
                  icon: Icons.description,
                ),
                _buildTextField(
                  controller: caloriesController,
                  labelText: 'Calories',
                  icon: Icons.local_fire_department,
                  keyboardType: TextInputType.number,
                ),
                _buildTextField(
                  controller: proteinController,
                  labelText: 'Protein (g)',
                  icon: Icons.restaurant_menu,
                  keyboardType: TextInputType.number,
                ),
                _buildTextField(
              controller: carbsController,
              labelText: 'Carbs (g)',
              icon: Icons.restaurant_menu,
              keyboardType: TextInputType.number,
            ),

                _buildTextField(
                  controller: fatController,
                  labelText: 'Fat (g)',
                  icon: Icons.bakery_dining,
                  keyboardType: TextInputType.number,
                ),
                _buildTextField(
                  controller: foodWeightController,
                  labelText: 'Weight (g)',
                  icon: Icons.line_weight,
                  keyboardType: TextInputType.number,
                ),
                SizedBox(height: 30),
                _isUploading
                    ? Center(child: CircularProgressIndicator())
                    : SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _handleAddFood,
                    style: ElevatedButton.styleFrom(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      backgroundColor: Colors.teal.shade500,
                    ),
                    child: Text(
                      'Add Food',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String labelText,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10.0),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        style: GoogleFonts.poppins(color: Colors.white),
        decoration: InputDecoration(
          labelText: labelText,
          labelStyle: GoogleFonts.poppins(color: Colors.white70),
          prefixIcon: Icon(icon, color: Colors.white70),
          filled: true,
          fillColor: Colors.white.withOpacity(0.2),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.0),
          ),
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(color: Colors.white70),
            borderRadius: BorderRadius.circular(12.0),
          ),
        ),
        validator: (value) =>
        value!.isEmpty ? 'Please enter $labelText' : null,
      ),
    );
  }
}