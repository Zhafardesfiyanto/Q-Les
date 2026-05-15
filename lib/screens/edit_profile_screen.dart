// lib/screens/edit_profile_screen.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../utils/app_constants.dart'; 

class EditProfileScreen extends StatefulWidget {
  final String currentName;
  final String currentEmail; 
  final UserRole currentRole; 
  final String? currentPhotoUrl;

  const EditProfileScreen({
    super.key,
    required this.currentName,
    required this.currentEmail,
    this.currentRole = UserRole.student,
    this.currentPhotoUrl,
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final TextEditingController _nameController = TextEditingController();
  
  User? _user;
  File? _imageFile;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadInitialData(); 
  }

  void _loadInitialData() {
    _user = FirebaseAuth.instance.currentUser;

    if (mounted) {
      setState(() {
        _nameController.text = widget.currentName;
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? pickedFile = await picker.pickImage(source: ImageSource.gallery, imageQuality: 75);

    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
      });
    }
  }

  String _getRoleText() {
    switch (widget.currentRole) {
      case UserRole.student:
        return 'Student';
      case UserRole.teacher:
        return 'Teacher';
      case UserRole.admin:
        return 'Admin';
    }
  }

  void _saveChanges() async {
    if (_nameController.text.isEmpty || _user == null || _isSaving) {
      if (!mounted) return;
      if (_nameController.text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Name cannot be empty!'), backgroundColor: Colors.red),
        );
      }
      return;
    }
    
    setState(() { _isSaving = true; }); 
    
    final String newName = _nameController.text.trim();
    
    try {
      // 0. Upload Foto Profil jika ada perubahan
      String? photoUrl = _user!.photoURL;
      if (_imageFile != null) {
        final storageRef = FirebaseStorage.instance
            .ref()
            .child('profile_pictures')
            .child('${_user!.uid}.jpg');
            
        await storageRef.putFile(_imageFile!);
        photoUrl = await storageRef.getDownloadURL();
        await _user!.updatePhotoURL(photoUrl);
      }

      // 1. Perbarui Nama di Firebase Authentication
      if (newName != _user!.displayName) {
        await _user!.updateDisplayName(newName);
      }
      
      // 2. Perbarui Nama dan Foto di Firestore
      await FirebaseFirestore.instance
          .collection('users')
          .doc(_user!.uid)
          .update({
            'name': newName,
            if (photoUrl != null) 'photoUrl': photoUrl,
          });

      if (!mounted) return; 
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Changes Saved!'),
          backgroundColor: Colors.green,
        ),
      );
      // Kirim sinyal 'true' ke Dashboard agar data direfresh
      Navigator.pop(context, true); 
      
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error updating profile: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() { _isSaving = false; }); 
      }
    }
  }
  
  ImageProvider? getBackgroundImage() {
    if (_imageFile != null) {
      return FileImage(_imageFile!);
    }
    if (widget.currentPhotoUrl != null) {
      return NetworkImage(widget.currentPhotoUrl!);
    }
    if (_user?.photoURL != null) {
      return NetworkImage(_user!.photoURL!);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final Color kPrimaryColorOpacity = kPrimaryColor.withValues(alpha: 0.1); 
    
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    
    final String displayEmail = widget.currentEmail; 
    
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Edit Profile',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.of(context).pop(false), 
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 20),
            
            // --- BAGIAN FOTO PROFIL ---
            Center(
              child: Column(
                children: [
                  Stack(
                    children: [
                      // Foto/Avatar Bulat
                      Container(
                        width: 140,
                        height: 140,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.grey[200],
                          image: getBackgroundImage() != null
                              ? DecorationImage(
                                  image: getBackgroundImage()!, 
                                  fit: BoxFit.cover,
                                )
                              : null,
                        ),
                        child: getBackgroundImage() == null
                            ? Icon(
                                Icons.person_outline,
                                size: 70,
                                color: Colors.grey[500],
                              )
                            : null,
                      ),
                      
                      // Ikon Kamera Kecil
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: GestureDetector(
                          onTap: _pickImage,
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: kPrimaryColor, 
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                            ),
                            child: const Icon(
                              Icons.camera_alt_outlined,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Tap camera icon to change photo',
                    style: TextStyle(color: Colors.grey[500], fontSize: 14),
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 40),

            // --- INPUT NAME ---
            Text(
              'Name',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.grey[800],
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey[300]!)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey[300]!)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: kPrimaryColor, width: 2)), 
              ),
            ),
            
            const SizedBox(height: 24),

            // --- INPUT EMAIL (Disabled) ---
            Text(
              'Email',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.grey[800],
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              readOnly: true,
              controller: TextEditingController(text: displayEmail), 
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.grey[100],
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
              style: TextStyle(color: Colors.grey[600]),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8.0, left: 4.0),
              child: Text(
                'Email cannot be changed',
                style: TextStyle(color: Colors.grey[500], fontSize: 12),
              ),
            ),

            const SizedBox(height: 24),

            // --- ROLE (Badge Style) ---
            Text(
              'Role',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.grey[800],
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: kPrimaryColorOpacity, 
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _getRoleText(),
                style: TextStyle(
                  color: kPrimaryColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),

            const SizedBox(height: 40),

            // --- TOMBOL SAVE ---
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveChanges, 
                style: ElevatedButton.styleFrom(
                  backgroundColor: kPrimaryColor, 
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                child: _isSaving 
                    ? const SizedBox(
                        height: 24, width: 24,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
                      )
                    : const Text(
                      'Save Changes',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}