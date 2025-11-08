import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firestore_service.dart';
import 'notification_service.dart';
import 'problems_page.dart';

class UserPage extends StatefulWidget {
  const UserPage({super.key});

  @override
  State<UserPage> createState() => _UserPageState();
}

class _UserPageState extends State<UserPage> {
  int _selectedIndex = 0;

  void _onItemTapped(int index) => setState(() => _selectedIndex = index);

  @override
  void dispose() {
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _selectedIndex == 0 ? 'Pond Feed Details' : 'My Problems',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: const Color(0xFF0288D1),
        elevation: 4,
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'logout') {
                FirebaseAuth.instance.signOut();
              }
            },
            icon: const Icon(Icons.account_circle, color: Colors.white, size: 30),
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                enabled: false,
                child: ListTile(
                  title: Text(user?.displayName ?? 'User', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(user?.email ?? 'No email'),
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem<String>(value: 'logout', child: ListTile(leading: Icon(Icons.logout), title: Text('Logout'))),
            ],
          ),
        ],
      ),
      body: Center(
        // Pass a callback to the FeedDetailsForm to start the timer
        child: IndexedStack(
          index: _selectedIndex,
          children: const [FeedDetailsForm(), ProblemsPage()],
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.food_bank),
            label: 'Feed Details',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.question_answer),
            label: 'Problems',
          ),
        ],
        currentIndex: _selectedIndex,
        selectedItemColor: const Color(0xFF01579B),
        onTap: _onItemTapped,
      ),
    );
  }
}

class FeedDetailsForm extends StatefulWidget {
  
  const FeedDetailsForm({super.key});

  @override
  State<FeedDetailsForm> createState() => _FeedDetailsFormState();
}

class _FeedDetailsFormState extends State<FeedDetailsForm> {
  // Move all form-related state and methods here from _UserPageState
  final _formKey = GlobalKey<FormState>();
  final TextEditingController speciesController = TextEditingController();
  final TextEditingController pondSizeController = TextEditingController();
  final TextEditingController feedController = TextEditingController();
  final TextEditingController feedQtyController = TextEditingController();
  final TextEditingController fishCountController = TextEditingController();
  final TextEditingController avgFishWeightController = TextEditingController();
  final FirestoreService _firestoreService = FirestoreService();
  final NotificationService _notificationService = NotificationService();

  String? selectedWaterType;
  TimeOfDay? selectedTime;
  List<TimeOfDay> selectedTimes = [];
  List<DocumentSnapshot> _scheduledFeeds = [];
  StreamSubscription? _feedStreamSubscription;
  Timer? _timer;


  @override
  void dispose() {
    speciesController.dispose();
    pondSizeController.dispose();
    feedController.dispose();
    feedQtyController.dispose();
    fishCountController.dispose();
    avgFishWeightController.dispose();
    _feedStreamSubscription?.cancel();
    _timer?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadScheduledFeeds();
  }

  void _loadScheduledFeeds() {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final stream = _firestoreService.getPondDataForUser(user.uid);

      _timer?.cancel(); // Cancel any existing timer
      _timer = Timer.periodic(const Duration(minutes: 1), (timer) => _checkFeedTimes());

      _feedStreamSubscription = stream.listen((snapshot) {
        if (mounted) {
          setState(() {
            _scheduledFeeds = snapshot.docs;
          });
        }
      });
    }
  }

  void _checkFeedTimes() {
    if (!mounted) return; // Don't do anything if the widget is not visible

    final now = TimeOfDay.now();
    final Set<String> speciesToNotify = {};

    for (final doc in _scheduledFeeds) { 
      final data = doc.data() as Map<String, dynamic>;
      if (data['time'] == null || data['species'] == null) continue;

      final timeParts = (data['time'] as String).split(':');
      final scheduledHour = int.parse(timeParts[0]);
      final scheduledMinute = int.parse(timeParts[1]);

      if (now.hour == scheduledHour && now.minute == scheduledMinute) {
        speciesToNotify.add(data['species']);
      }
    }

    for (final species in speciesToNotify) {
      _showFeedTimeDialog(species);
    }
  }

  void _showFeedTimeDialog(String species) {
    // Use the context from the FeedDetailsForm state
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Feed Time! 🐟', style: TextStyle(color: Color(0xFF01579B), fontWeight: FontWeight.bold)),
        content: Text('It\'s time to feed your $species.', style: const TextStyle(fontSize: 16)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK', style: TextStyle(color: Color(0xFF0288D1))),
          )
        ],
      ),
    );
  }

  Future<void> _saveData() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (selectedTimes.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select at least one feeding time.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    _formKey.currentState!.save();
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) throw Exception("User not logged in");
      
      for (final scheduledTime in selectedTimes) {
        await _firestoreService.addPondData(
          userId: userId,
          waterType: selectedWaterType,
          species: speciesController.text,
          pondSize: pondSizeController.text,
          feed: feedController.text,
          feedQuantity: feedQtyController.text,
          fishCount: fishCountController.text,
          avgFishWeight: avgFishWeightController.text,
          time: '${scheduledTime.hour}:${scheduledTime.minute}',
        );

        if (mounted) {
          _notificationService.scheduleFeedNotification(
            time: scheduledTime,
            species: speciesController.text,
          );
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Data saved successfully for ${selectedTimes.length} feeding time(s)!'),
            backgroundColor: const Color(0xFF0288D1),
          ),
        );
      }
      
      _resetForm();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to save data: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _resetForm() {
    _formKey.currentState!.reset();
    setState(() {
      selectedTime = null;
      selectedTimes.clear();
      selectedWaterType = null;
    });
  }

  Future<void> _pickTime(FormFieldState<List<TimeOfDay>> state) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: selectedTime ?? TimeOfDay.now(),
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF0288D1),
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      if (!selectedTimes.any((time) => 
          time.hour == picked.hour && time.minute == picked.minute)) {
        selectedTimes.add(picked);
      }
      setState(() {
        selectedTime = picked;
      });
      state.didChange(selectedTimes);
    }
  }

  void _removeTime(TimeOfDay timeToRemove) {
    setState(() {
      selectedTimes.remove(timeToRemove);
    });
  }

  Widget _buildDesktopLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _buildFormFields(),
          ),
        ),
        const SizedBox(width: 24),
        Expanded(
          flex: 1, 
          child: Column(
            children: [
              _buildSelectedTimesSection(),
              // You can add other info cards here for desktop
            ],
          )
        ),
      ],
    );
  }

  Widget _buildMobileLayout() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ..._buildFormFields(),
        const SizedBox(height: 20),
        const SizedBox(height: 20),
        _buildSelectedTimesSection(),
      ],
    );
  }

  List<Widget> _buildFormFields() {
    return [
      // Water Type Dropdown
      Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: DropdownButtonFormField<String>(
            decoration: const InputDecoration(
              labelText: 'Water Type',
              labelStyle: TextStyle(color: Colors.blueGrey),
              border: InputBorder.none,
              icon: Icon(Icons.water_drop, color: Color(0xFF0288D1)),
            ),
            items: ['Fresh', 'Salt']
                .map((type) => DropdownMenuItem(
                      value: type,
                      child: Text(type),
                    ))
                .toList(),
            onChanged: (value) => setState(() => selectedWaterType = value),
            validator: (value) =>
                value == null ? 'Please select a water type.' : null,
            style: const TextStyle(color: Color(0xFF01579B)),
          ),
        ),
      ),
      const SizedBox(height: 16),

      // Species Field
      _buildTextField(
        controller: speciesController,
        label: 'Species',
        icon: Icons.pets,
        validator: (value) => value!.isEmpty ? 'Please enter a species.' : null,
      ),
      const SizedBox(height: 16),

      // Pond Size Field
      _buildTextField(
        controller: pondSizeController,
        label: 'Pond Size',
        icon: Icons.square_foot,
        validator: (value) => value!.isEmpty ? 'Please enter a pond size.' : null,
      ),
      const SizedBox(height: 16),

      // Fish Count Field
      _buildTextField(
        controller: fishCountController,
        label: 'Number of Fish (Optional)',
        icon: Icons.format_list_numbered,
      ),
      const SizedBox(height: 16),

      // Average Fish Weight Field
      _buildTextField(
        controller: avgFishWeightController,
        label: 'Avg. Fish Weight in grams (Optional)',
        icon: Icons.monitor_weight_outlined,
      ),
      const SizedBox(height: 16),

      // Feed Type Field
      _buildTextField(
        controller: feedController,
        label: 'Feed Type',
        icon: Icons.restaurant,
        validator: (value) => value!.isEmpty ? 'Please enter a feed type.' : null,
      ),
      const SizedBox(height: 16),

      // Feed Quantity Field
      _buildTextField(
        controller: feedQtyController,
        label: 'Feed Quantity',
        icon: Icons.scale,
        validator: (value) => value!.isEmpty ? 'Please enter a feed quantity.' : null,
      ),
      const SizedBox(height: 20),

      // Time Picker Section
      Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FormField<List<TimeOfDay>>(
            initialValue: selectedTimes,
            validator: (value) =>
                value == null || value.isEmpty ? 'Please pick at least one time.' : null,
            builder: (FormFieldState<List<TimeOfDay>> state) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.access_time, color: Color(0xFF0288D1)),
                      const SizedBox(width: 8),
                      const Text(
                        'Feeding Times',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF01579B),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF0288D1), Color(0xFF01579B)],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x40000000),
                              blurRadius: 6,
                              offset: Offset(0, 3),
                            ),
                          ],
                        ),
                        child: ElevatedButton(
                          onPressed: () => _pickTime(state),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'Add Time',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (state.hasError)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        state.errorText!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
      const SizedBox(height: 20),

      // Save Button
      Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF0288D1), Color(0xFF01579B)],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 8,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: ElevatedButton(
          onPressed: _saveData,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text(
            'Save Details',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
      ),
    ];
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? Function(String?)? validator,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: TextFormField(
        controller: controller,
        validator: validator,
        style: const TextStyle(color: Color(0xFF01579B)),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Colors.blueGrey),
          prefixIcon: Icon(icon, color: const Color(0xFF0288D1)),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFB3E5FC), width: 1),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF0288D1), width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        ),
      ),
    );
  }

  Widget _buildSelectedTimesSection() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white, Color(0xFFE1F5FE)],
          ),
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.schedule, color: Color(0xFF0288D1)),
                  SizedBox(width: 8),
                  Text(
                    'Selected Feeding Times',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF01579B),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (selectedTimes.isEmpty)
                const Text(
                  'No times added yet\nTap "Add Time" to schedule feeding',
                  style: TextStyle(
                    color: Colors.blueGrey,
                    fontStyle: FontStyle.italic,
                  ),
                  textAlign: TextAlign.center,
                )
              else
                ...selectedTimes.map((time) => _buildTimeChip(time)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTimeChip(TimeOfDay time) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Card(
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ListTile(
          leading: const Icon(Icons.access_time, color: Color(0xFF0288D1)),
          title: Text(
            time.format(context),
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: Color(0xFF01579B),
            ),
          ),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.red),
            onPressed: () => _removeTime(time),
            tooltip: 'Remove time',
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width >= 768;
    return SingleChildScrollView(
      child: Container(
        color: const Color(0xFFE3F2FD),
        padding: EdgeInsets.symmetric(
          horizontal: isDesktop ? 32 : 16,
          vertical: 16,
        ),
        child: Form(
          key: _formKey,
          child: LayoutBuilder(
            
            builder: (context, constraints) {
              return constraints.maxWidth >= 768 ? _buildDesktopLayout() : _buildMobileLayout();
            },
          ),
        ),
      ),
    );
  }

  // ignore: unused_element
  Widget _buildSavedSchedulesList() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white, Color(0xFFE1F5FE)],
          ),
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.history, color: Color(0xFF0288D1)),
                  SizedBox(width: 8),
                  Text(
                    'Your Saved Schedules',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF01579B),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_scheduledFeeds.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(8.0),
                    child: Text(
                      'You have no saved schedules yet.',
                      style: TextStyle(
                        color: Colors.blueGrey,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                )
              else
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _scheduledFeeds.length,
                  itemBuilder: (context, index) {
                    final doc = _scheduledFeeds[index];
                    final data = doc.data() as Map<String, dynamic>;
                    return Card(
                      elevation: 1,
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: ListTile(
                        leading: const Icon(Icons.food_bank_outlined, color: Color(0xFF0288D1)),
                        title: Text(
                          data['species'] ?? 'Unknown Species',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          'Feed: ${data['feed'] ?? '-'} | Qty: ${data['feed_quantity'] ?? '-'}',
                        ),
                        trailing: Text(
                          data['time'] ?? '--:--',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                            color: Color(0xFF01579B),
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}