import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cuk_commit/core/services/supabase_storage_service.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../providers/profile_provider.dart';
import '../../../core/constants/color_constants.dart';
import '../../../core/widgets/custom_button.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({Key? key}) : super(key: key);

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _bioController;
  late TextEditingController _departmentController;

  String? _program;
  String? _year;
  String? _matchPreference;

  final List<String> _years = const ["1st", "2nd", "3rd", "4th", "5th"];
  final List<String> _programs = const ["UG", "PG", "PhD"];

  bool _isloading = false;
  bool _isUpdatingPhoto = false;
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();

    final provider = Provider.of<ProfileProvider>(context, listen: false);
    final profile = provider.profileDetails;

    _nameController = TextEditingController(text: profile?.name ?? '');
    _bioController = TextEditingController(text: profile?.bio ?? '');
    _departmentController = TextEditingController(
      text: profile?.department ?? '',
    );

    _program = profile?.program;
    _year = profile?.year;
    _matchPreference = profile?.matchPreference;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    _departmentController.dispose();
    super.dispose();
  }

  String? _primaryPhotoUrl(ProfileProvider provider) {
    final photos = provider.userPhotos ?? [];
    if (photos.isEmpty) return null;
    final primary = photos.where((p) => p.isPrimary == true).firstOrNull;
    final chosen = primary ?? photos.first;
    final raw = chosen.url;
    if (raw == null || raw.isEmpty) return null;
    return raw.startsWith('http')
        ? raw
        : SupabaseStorageService.publicUrl(raw);
  }

  Future<void> _showPhotoOptions() async {
    if (_isUpdatingPhoto) return;
    final provider = context.read<ProfileProvider>();
    final hasPhoto = _primaryPhotoUrl(provider) != null;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDarkMode ? Colors.grey.shade900 : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Choose from gallery'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pickAndUploadPhoto(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Take a photo'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pickAndUploadPhoto(ImageSource.camera);
                },
              ),
              if (hasPhoto)
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.red,
                  ),
                  title: const Text(
                    'Remove profile photo',
                    style: TextStyle(color: Colors.red),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _confirmRemovePhoto();
                  },
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickAndUploadPhoto(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1080,
      );
      if (picked == null || !mounted) return;

      setState(() => _isUpdatingPhoto = true);
      final success = await context
          .read<ProfileProvider>()
          .setPrimaryProfilePhoto(File(picked.path));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? 'Profile photo updated'
                : 'Could not update profile photo. Please try again.',
          ),
          backgroundColor: success ? Colors.green : Colors.red,
        ),
      );
    } catch (e) {
      debugPrint('EditProfileScreen._pickAndUploadPhoto error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not pick photo. Please try again.'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isUpdatingPhoto = false);
    }
  }

  Future<void> _confirmRemovePhoto() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove profile photo?'),
        content: const Text(
          'Your current profile photo will be permanently removed.',
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isUpdatingPhoto = true);
    final success =
        await context.read<ProfileProvider>().removePrimaryProfilePhoto();
    if (!mounted) return;
    setState(() => _isUpdatingPhoto = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Profile photo removed'
              : 'Could not remove profile photo. Please try again.',
        ),
        backgroundColor: success ? Colors.green : Colors.red,
      ),
    );
  }

  Future<void> _saveProfile() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isloading = true;
      });

      final provider = Provider.of<ProfileProvider>(context, listen: false);
      final currentProfile = provider.profileDetails;

      if (currentProfile != null) {
        final updatedProfile = currentProfile.copyWith(
          name: _nameController.text,
          bio: _bioController.text,
          department: _departmentController.text,
          program: _program ?? '',
          year: _year ?? '',
          matchPreference: _matchPreference ?? '',
        );

        await provider.updateProfileDetails(updatedProfile);

        setState(() {
          _isloading = false;
        });

        if (provider.error != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(provider.error!),
              backgroundColor: Colors.red,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Profile updated successfully!'),
              backgroundColor: Colors.green,
            ),
          );

          Navigator.pop(context);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    final backgroundColor = isDarkMode
        ? AppColors.backgroundDark
        : Colors.grey.shade50;

    final cardColor = isDarkMode ? Colors.grey.shade900 : Colors.white;

    final textColor = isDarkMode ? Colors.white : AppColors.textPrimaryLight;

    // final hintColor = isDarkMode ? Colors.grey.shade500 : Colors.grey.shade600;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Text(
          'Edit Profile',
          style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
        ),
        backgroundColor: cardColor,
        elevation: 0,
        iconTheme: IconThemeData(
          color: isDarkMode ? Colors.white : Colors.grey.shade800,
        ),
      ),
      body: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Profile Header
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 24),
                decoration: BoxDecoration(
                  color: cardColor,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Consumer<ProfileProvider>(
                      builder: (context, provider, _) {
                        final photoUrl = _primaryPhotoUrl(provider);
                        return Semantics(
                          button: true,
                          label: photoUrl != null
                              ? 'Change or remove profile photo'
                              : 'Add profile photo',
                          child: InkWell(
                            onTap: _showPhotoOptions,
                            borderRadius: BorderRadius.circular(56),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                ClipOval(
                                  child: Container(
                                    width: 100,
                                    height: 100,
                                    color: isDarkMode
                                        ? Colors.grey.shade800
                                        : Colors.grey.shade200,
                                    child: photoUrl != null
                                        ? CachedNetworkImage(
                                            imageUrl: photoUrl,
                                            fit: BoxFit.cover,
                                            memCacheWidth: 300,
                                            memCacheHeight: 300,
                                            errorWidget: (_, __, ___) => Icon(
                                              Icons.person,
                                              size: 50,
                                              color: isDarkMode
                                                  ? Colors.grey.shade600
                                                  : Colors.grey.shade400,
                                            ),
                                          )
                                        : Icon(
                                            Icons.person,
                                            size: 50,
                                            color: isDarkMode
                                                ? Colors.grey.shade600
                                                : Colors.grey.shade400,
                                          ),
                                  ),
                                ),
                                if (_isUpdatingPhoto)
                                  Container(
                                    width: 100,
                                    height: 100,
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.45),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Center(
                                      child: SizedBox(
                                        width: 26,
                                        height: 26,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                Positioned(
                                  bottom: 0,
                                  right: 0,
                                  child: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: cardColor,
                                        width: 2,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.camera_alt_rounded,
                                      size: 16,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _isUpdatingPhoto ? null : _showPhotoOptions,
                      child: const Text(
                        'Change or remove photo',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSectionHeader('Basic Information', isDarkMode),

                    _buildCard(
                      isDarkMode: isDarkMode,
                      cardColor: cardColor,
                      child: _buildTextField(
                        controller: _nameController,
                        labelText: 'Name',
                        icon: Icons.person_outline,
                        isDarkMode: isDarkMode,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter your name';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(height: 5),
                    _buildCard(
                      isDarkMode: isDarkMode,
                      cardColor: cardColor,
                      child: _buildTextField(
                        controller: _bioController,
                        labelText: 'Bio',
                        icon: Icons.person_outline,
                        isDarkMode: isDarkMode,
                        maxLines: 5,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter your bio';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(height: 5),
                    _buildCard(
                      isDarkMode: isDarkMode,
                      cardColor: cardColor,
                      child: _buildTextField(
                        controller: _departmentController,
                        labelText: 'Department',
                        icon: Icons.person_outline,
                        isDarkMode: isDarkMode,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter your department';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(height: 5),
                    _buildCard(
                      isDarkMode: isDarkMode,
                      cardColor: cardColor,
                      child: _buildDropdown(
                        label: 'Program',
                        icon: Icons.workspace_premium_outlined,
                        items: _programs,
                        value: _program,
                        onChanged: (val) => setState(() => _program = val),
                        isDarkMode: isDarkMode,
                      ),
                    ),
                    const SizedBox(height: 5),
                    _buildCard(
                      isDarkMode: isDarkMode,
                      cardColor: cardColor,
                      child: _buildDropdown(
                        label: 'Year',
                        icon: Icons.school_outlined,
                        items: _years,
                        value: _year,
                        onChanged: (val) => setState(() => _year = val),
                        isDarkMode: isDarkMode,
                      ),
                    ),
                    const SizedBox(height: 5),
                    _buildCard(
                      isDarkMode: isDarkMode,
                      cardColor: cardColor,
                      child: _buildDropdown(
                        label: 'Match Preference',
                        icon: Icons.favorite_border,
                        items: const ['Male', 'Female', 'Both'],
                        value: _matchPreference,
                        onChanged: (val) => setState(() => _matchPreference = val),
                        isDarkMode: isDarkMode,
                      ),
                    ),

                    const SizedBox(height: 32),

                    CustomButton(
                      text: 'Save Changes',
                      onPressed: _isloading ? null : _saveProfile,
                      isLoading: _isloading,
                      type: ButtonType.primary,
                    ),

                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String labelText,
    required IconData icon,
    required bool isDarkMode,
    String? hintText,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    final textColor = isDarkMode ? Colors.white : Colors.black;

    final hintColor = isDarkMode ? Colors.grey.shade500 : Colors.grey.shade600;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: AppColors.primary, size: 20),
            const SizedBox(width: 8),
            Text(labelText, style: TextStyle(color: hintColor, fontSize: 14)),
          ],
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          maxLines: maxLines,
          validator: validator,
          style: TextStyle(color: textColor, fontSize: 16),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: TextStyle(
              color: isDarkMode ? Colors.grey.shade700 : Colors.grey.shade400,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 12,
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            filled: true,
            fillColor: isDarkMode
                ? Colors.grey.shade800.withValues(alpha: 0.3)
                : Colors.white,
          ),
        ),
      ],
    );
  }

  Widget _buildDropdown({
    required String label,
    required IconData icon,
    required List<String> items,
    required String? value,
    required ValueChanged<String?> onChanged,
    required bool isDarkMode,
  }) {
    final textColor = isDarkMode ? Colors.white : Colors.black;
    final hintColor = isDarkMode ? Colors.grey.shade500 : Colors.grey.shade600;
    final fieldColor = isDarkMode
        ? Colors.grey.shade900.withValues(alpha: 0.35)
        : Colors.grey.shade100;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: AppColors.primary, size: 20),
            const SizedBox(width: 8),
            Text(label, style: TextStyle(color: hintColor, fontSize: 14)),
          ],
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField2<String>(
          value: value,
          isExpanded: true,
          decoration: InputDecoration(
            filled: true,
            fillColor: fieldColor,
            contentPadding: const EdgeInsets.symmetric(
              vertical: 12,
              horizontal: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
          ),
          hint: Text(
            "Select",
            style: TextStyle(color: hintColor, fontWeight: FontWeight.w500),
          ),
          style: TextStyle(
            color: textColor,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          items: items
              .map(
                (item) => DropdownMenuItem<String>(
                  value: item,
                  child: Text(
                    item,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              )
              .toList(),
          onChanged: onChanged,
          dropdownStyleData: DropdownStyleData(
            maxHeight: 260,
            decoration: BoxDecoration(
              color: isDarkMode ? Colors.grey.shade900 : Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  blurRadius: 18,
                  spreadRadius: 0,
                  color: Colors.black.withOpacity(0.14),
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            padding: const EdgeInsets.symmetric(vertical: 6),
            scrollbarTheme: ScrollbarThemeData(
              radius: const Radius.circular(50),
              thickness: WidgetStateProperty.all(4),
              thumbVisibility: WidgetStateProperty.all(true),
            ),
          ),
          buttonStyleData: const ButtonStyleData(
            height: 56,
            padding: EdgeInsets.only(right: 8),
          ),
          iconStyleData: IconStyleData(
            icon: Icon(
              Icons.keyboard_arrow_down_rounded,
              color: isDarkMode ? Colors.grey.shade400 : Colors.grey.shade600,
            ),
          ),
          menuItemStyleData: const MenuItemStyleData(
            height: 48,
            padding: EdgeInsets.symmetric(horizontal: 14),
          ),
        ),
      ],
    );
  }

  Widget _buildCard({
    required Widget child,
    required bool isDarkMode,
    required Color cardColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildSectionHeader(String title, bool isDarkMode) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: isDarkMode ? Colors.white : Colors.black,
        ),
      ),
    );
  }
}
