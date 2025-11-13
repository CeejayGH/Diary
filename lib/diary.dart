import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'dashboard.dart';

class DiaryEntry {
  final String id;
  final DateTime date;
  final String content;
  final String dayName;
  final String dateString;

  DiaryEntry({
    required this.id,
    required this.date,
    required this.content,
    required this.dayName,
    required this.dateString,
  });

  Map<String, dynamic> toMap() {
    return {
      'timestamp': date.millisecondsSinceEpoch,
      'content': content,
      'dayName': dayName,
      'userId': FirebaseAuth.instance.currentUser?.uid,
      'dateString': dateString,
    };
  }

  factory DiaryEntry.fromRealtime(String id, Map<dynamic, dynamic> data) {
    final int ts = data['timestamp'] ?? DateTime.now().millisecondsSinceEpoch;
    return DiaryEntry(
      id: id,
      date: DateTime.fromMillisecondsSinceEpoch(ts),
      content: data['content'] ?? '',
      dayName: data['dayName'] ?? '',
      dateString: data['dateString'] ?? _generateDateString(DateTime.fromMillisecondsSinceEpoch(ts)),
    );
  }

  static String _generateDateString(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }
}

class DiaryScreen extends StatefulWidget {
  final DateTime? initialDate;

  const DiaryScreen({super.key, this.initialDate});

  @override
  State<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends State<DiaryScreen> {
  int _selectedIndex = 1;
  late DateTime _selectedDate;
  final FirebaseDatabase _database = FirebaseDatabase.instance;
  final String? _userId = FirebaseAuth.instance.currentUser?.uid;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate ?? DateTime.now();
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  void _onDateSelected(DateTime date) {
    setState(() {
      _selectedDate = date;
    });
  }

  bool _isSelectedDateToday() {
    DateTime now = DateTime.now();
    DateTime today = DateTime(now.year, now.month, now.day);
    DateTime selectedDate = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);
    return selectedDate.isAtSameMomentAs(today);
  }

  bool _isDateInPast(DateTime date) {
    DateTime now = DateTime.now();
    DateTime today = DateTime(now.year, now.month, now.day);
    DateTime dateOnly = DateTime(date.year, date.month, date.day);
    return dateOnly.isBefore(today);
  }

  bool _isDateInFuture(DateTime date) {
    DateTime now = DateTime.now();
    DateTime today = DateTime(now.year, now.month, now.day);
    DateTime dateOnly = DateTime(date.year, date.month, date.day);
    return dateOnly.isAfter(today);
  }

  bool _isSameDay(DateTime date1, DateTime date2) {
    return date1.year == date2.year &&
        date1.month == date2.month &&
        date1.day == date2.day;
  }

  String _generateDateString(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  String _formatTimeWithAMPM(DateTime date) {
    int hour = date.hour;
    int minute = date.minute;
    String period = hour >= 12 ? 'PM' : 'AM';

    if (hour > 12) {
      hour = hour - 12;
    } else if (hour == 0) {
      hour = 12;
    }

    return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')} $period';
  }

  void _navigateToWriteEntry(DateTime date) {
    if (!_isSelectedDateToday()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You can only write diary entries for today'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => WriteEntryScreen(
          date: date,
          onSaveEntry: (content) {
            _saveEntry(date, content);
          },
        ),
      ),
    );
  }

  void _navigateToViewEntry(DiaryEntry entry) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ViewEntryScreen(
          entry: entry,
          onUpdateEntry: (updatedContent) {
            _updateEntry(entry, updatedContent);
          },
          onDeleteEntry: () {
            _deleteEntry(entry);
          },
          canEdit: !_isDateInPast(entry.date),
        ),
      ),
    );
  }

  Future<void> _deleteEntry(DiaryEntry entry) async {
    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete Entry'),
          content: const Text('Are you sure you want to delete this diary entry?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Delete', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );

    if (confirm == true && _userId != null) {
      try {
        final ref = _database.ref('users/$_userId/diary_entries/${entry.id}');
        await ref.remove();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Diary entry deleted'),
              duration: Duration(seconds: 2),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error deleting entry: $e'),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    }
  }

  Future<void> _saveEntry(DateTime date, String content) async {
    if (_userId == null || content.trim().isEmpty) return;

    try {
      DateTime currentTime = DateTime.now();
      String dateString = _generateDateString(date);

      DiaryEntry newEntry = DiaryEntry(
        id: '',
        date: currentTime,
        content: content,
        dayName: _getDayName(date.weekday),
        dateString: dateString,
      );

      final ref = _database.ref('users/$_userId/diary_entries').push();
      await ref.set(newEntry.toMap());

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Diary entry saved'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving entry: $e'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Future<void> _updateEntry(DiaryEntry oldEntry, String updatedContent) async {
    if (_userId == null) return;

    try {
      if (updatedContent.trim().isEmpty) {
        await _deleteEntry(oldEntry);
      } else {
        final ref = _database.ref('users/$_userId/diary_entries/${oldEntry.id}');
        await ref.update({
          'content': updatedContent,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Entry updated successfully'),
              duration: Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating entry: $e'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  String _getDayName(int weekday) {
    const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    return days[weekday - 1];
  }

  @override
  Widget build(BuildContext context) {
    if (_userId == null) {
      return const Scaffold(
        body: Center(child: Text('Please log in to view your diary')),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF7DBCC3),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: const BoxDecoration(
                color: Color(0xFF5A7C85),
              ),
              child: Text(
                'DIARY',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: MediaQuery.of(context).size.width > 600 ? 28 : 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 2,
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: () {
                      setState(() {
                        _selectedDate = DateTime(_selectedDate.year, _selectedDate.month - 1);
                      });
                    },
                    icon: const Icon(Icons.chevron_left, size: 28, color: Colors.black),
                  ),
                  Text(
                    '${_getMonthName(_selectedDate.month)} ${_selectedDate.year}',
                    style: TextStyle(
                      fontSize: MediaQuery.of(context).size.width > 600 ? 24 : 20,
                      fontWeight: FontWeight.w600,
                      color: Colors.black,
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      setState(() {
                        _selectedDate = DateTime(_selectedDate.year, _selectedDate.month + 1);
                      });
                    },
                    icon: const Icon(Icons.chevron_right, size: 28, color: Colors.black),
                  ),
                ],
              ),
            ),

            _buildCalendar(),

            Expanded(
              child: Container(
                margin: const EdgeInsets.all(16),
                child: StreamBuilder<DatabaseEvent>(
                  stream: _database
                      .ref('users/$_userId/diary_entries')
                      .orderByChild('dateString')
                      .equalTo(_generateDateString(_selectedDate))
                      .onValue,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                        child: Text('Error: ${snapshot.error}'),
                      );
                    }

                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: CircularProgressIndicator(),
                      );
                    }

                    final event = snapshot.data;
                    if (event == null || event.snapshot.value == null) {
                      return Center(
                        child: Text(
                          'No diary entries for ${_selectedDate.month}/${_selectedDate.day}/${_selectedDate.year}.\ ${_isSelectedDateToday() ? 'Tap the + button to create one!' : ''}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: MediaQuery.of(context).size.width > 600 ? 18 : 16,
                            color: Colors.white,
                          ),
                        ),
                      );
                    }

                    final Map<dynamic, dynamic> map = event.snapshot.value as Map<dynamic, dynamic>;
                    List<DiaryEntry> entries = [];
                    map.forEach((key, value) {
                      if (value is Map) {
                        entries.add(DiaryEntry.fromRealtime(key, value));
                      }
                    });

                    // Sort locally by timestamp descending
                    entries.sort((a, b) => b.date.compareTo(a.date));

                    return ListView.builder(
                      itemCount: entries.length,
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${entry.dayName} - ${entry.date.month.toString().padLeft(2, '0')}/${entry.date.day.toString().padLeft(2, '0')}/${entry.date.year}',
                                      style: TextStyle(
                                        fontSize: MediaQuery.of(context).size.width > 600 ? 18 : 16,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFF2C5F66),
                                      ),
                                    ),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        onPressed: () => _navigateToViewEntry(entry),
                                        icon: const Icon(Icons.visibility, color: Color(0xFF2C5F66)),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton(
                                        onPressed: () => _deleteEntry(entry),
                                        icon: const Icon(Icons.delete, color: Colors.red),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              GestureDetector(
                                onTap: () => _navigateToViewEntry(entry),
                                child: Text(
                                  entry.content.length > 100
                                      ? '${entry.content.substring(0, 100)}...'
                                      : entry.content,
                                  style: TextStyle(
                                    fontSize: MediaQuery.of(context).size.width > 600 ? 16 : 14,
                                    color: const Color(0xFF2C5F66),
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: _isSelectedDateToday()
          ? FloatingActionButton(
              onPressed: () => _navigateToWriteEntry(_selectedDate),
              backgroundColor: const Color(0xFF2C5F66),
              child: const Icon(Icons.edit, color: Colors.white, size: 28),
            )
          : null,
    );
  }

  Widget _buildCalendar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Colors.black, width: 2),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: ['S', 'M', 'T', 'W', 'T', 'F', 'S'].map((day) =>
                  Text(
                    day,
                    style: TextStyle(
                      fontSize: MediaQuery.of(context).size.width > 600 ? 18 : 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.black,
                    ),
                  )).toList(),
            ),
          ),

          ..._buildCalendarWeeks(),
        ],
      ),
    );
  }

  List<Widget> _buildCalendarWeeks() {
    List<Widget> weeks = [];
    DateTime firstDayOfMonth = DateTime(_selectedDate.year, _selectedDate.month, 1);
    DateTime lastDayOfMonth = DateTime(_selectedDate.year, _selectedDate.month + 1, 0);

    int startingWeekday = firstDayOfMonth.weekday == 7 ? 0 : firstDayOfMonth.weekday;
    int daysInMonth = lastDayOfMonth.day;

    List<Widget> days = [];

    for (int i = 0; i < startingWeekday; i++) {
      days.add(Container());
    }

    for (int day = 1; day <= daysInMonth; day++) {
      DateTime date = DateTime(_selectedDate.year, _selectedDate.month, day);
      DateTime now = DateTime.now();
      DateTime today = DateTime(now.year, now.month, now.day);

      bool isSelected = _isSameDay(date, _selectedDate);
      bool isFuture = _isDateInFuture(date);
      bool isPast = _isDateInPast(date);
      bool isToday = _isSameDay(date, today);

      days.add(
        GestureDetector(
          onTap: isFuture ? null : () => _onDateSelected(date),
          child: StreamBuilder<DatabaseEvent>(
            stream: _database
                .ref('users/$_userId/diary_entries')
                .orderByChild('dateString')
                .equalTo(_generateDateString(date))
                .onValue,
            builder: (context, snapshot) {
              bool hasEntry = false;
              if (snapshot.hasData && snapshot.data!.snapshot.value != null) {
                final v = snapshot.data!.snapshot.value;
                if (v is Map && v.isNotEmpty) hasEntry = true;
              }

              return Container(
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0xFF2C5F66)
                      : isToday
                          ? const Color(0xFF7DBCC3).withOpacity(0.3)
                          : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  border: isToday && !isSelected
                      ? Border.all(color: const Color(0xFF2C5F66), width: 2)
                      : null,
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Text(
                      day.toString(),
                      style: TextStyle(
                        fontSize: MediaQuery.of(context).size.width > 600 ? 18 : 16,
                        fontWeight: FontWeight.w600,
                        color: isSelected
                            ? Colors.white
                            : (isFuture || (isPast && !hasEntry))
                                ? Colors.grey.withOpacity(0.4)
                                : Colors.black,
                      ),
                    ),
                    if (hasEntry && !isFuture)
                      Positioned(
                        bottom: 2,
                        child: Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            color: isSelected ? Colors.white : const Color(0xFF2C5F66),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      );
    }

    for (int i = 0; i < days.length; i += 7) {
      List<Widget> week = days.skip(i).take(7).toList();
      while (week.length < 7) {
        week.add(Container());
      }

      weeks.add(
        SizedBox(
          height: 40,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: week.map((day) => Expanded(child: Center(child: day))).toList(),
          ),
        ),
      );
    }

    return weeks;
  }

  String _getMonthName(int month) {
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    return months[month - 1];
  }
}

class ViewEntryScreen extends StatefulWidget {
  final DiaryEntry entry;
  final Function(String) onUpdateEntry;
  final VoidCallback onDeleteEntry;
  final bool canEdit;

  const ViewEntryScreen({
    super.key,
    required this.entry,
    required this.onUpdateEntry,
    required this.onDeleteEntry,
    required this.canEdit,
  });

  @override
  State<ViewEntryScreen> createState() => _ViewEntryScreenState();
}

class _ViewEntryScreenState extends State<ViewEntryScreen> {
  late TextEditingController _textController;
  bool _isEditing = false;
  String _originalContent = '';

  @override
  void initState() {
    super.initState();
    _originalContent = widget.entry.content;
    _textController = TextEditingController(text: widget.entry.content);
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _toggleEditMode() {
    setState(() {
      if (_isEditing) {
        widget.onUpdateEntry(_textController.text);
        _originalContent = _textController.text;
      }
      _isEditing = !_isEditing;
    });
  }

  void _cancelEdit() {
    setState(() {
      _textController.text = _originalContent;
      _isEditing = false;
    });
  }

  String _formatTimeWithAMPM(DateTime date) {
    int hour = date.hour;
    int minute = date.minute;
    String period = hour >= 12 ? 'PM' : 'AM';

    if (hour > 12) {
      hour = hour - 12;
    } else if (hour == 0) {
      hour = 12;
    }

    return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')} $period';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF5A7C85),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: () {
                      if (_isEditing && _textController.text != _originalContent) {
                        showDialog(
                          context: context,
                          builder: (BuildContext context) {
                            return AlertDialog(
                              title: const Text('Unsaved Changes'),
                              content: const Text('You have unsaved changes. Do you want to save them?'),
                              actions: [
                                TextButton(
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                    Navigator.of(context).pop();
                                  },
                                  child: const Text('Discard'),
                                ),
                                TextButton(
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                    widget.onUpdateEntry(_textController.text);
                                    Navigator.of(context).pop();
                                  },
                                  child: const Text('Save'),
                                ),
                              ],
                            );
                          },
                        );
                      } else {
                        Navigator.pop(context);
                      }
                    },
                    icon: const Icon(
                      Icons.arrow_back,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  Text(
                    '${widget.entry.date.month.toString().padLeft(2, '0')}/${widget.entry.date.day.toString().padLeft(2, '0')}/${widget.entry.date.year}',
                    style: TextStyle(
                      fontSize: MediaQuery.of(context).size.width > 600 ? 22 : 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  _isEditing
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              onPressed: _cancelEdit,
                              icon: const Icon(
                                Icons.close,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                            IconButton(
                              onPressed: _toggleEditMode,
                              icon: const Icon(
                                Icons.check,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                          ],
                        )
                      : widget.canEdit
                          ? IconButton(
                              onPressed: _toggleEditMode,
                              icon: const Icon(
                                Icons.edit,
                                color: Colors.white,
                                size: 28,
                              ),
                            )
                          : const SizedBox(width: 48),
                ],
              ),
            ),

            Expanded(
              child: Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          widget.entry.dayName,
                          style: TextStyle(
                            fontSize: MediaQuery.of(context).size.width > 600 ? 20 : 18,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF2C5F66),
                          ),
                        ),
                        Text(
                          _formatTimeWithAMPM(widget.entry.date),
                          style: TextStyle(
                            fontSize: MediaQuery.of(context).size.width > 600 ? 20 : 18,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF2C5F66),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    Expanded(
                      child: _isEditing
                          ? TextField(
                              controller: _textController,
                              maxLines: null,
                              expands: true,
                              textAlignVertical: TextAlignVertical.top,
                              decoration: const InputDecoration(
                                border: InputBorder.none,
                                hintText: 'Edit your diary entry...',
                                hintStyle: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 16,
                                ),
                              ),
                              style: TextStyle(
                                fontSize: MediaQuery.of(context).size.width > 600 ? 18 : 16,
                                color: const Color(0xFF2C5F66),
                                height: 1.5,
                              ),
                            )
                          : SingleChildScrollView(
                              child: Text(
                                widget.entry.content,
                                style: TextStyle(
                                  fontSize: MediaQuery.of(context).size.width > 600 ? 18 : 16,
                                  color: const Color(0xFF2C5F66),
                                  height: 1.5,
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class WriteEntryScreen extends StatefulWidget {
  final DateTime date;
  final Function(String) onSaveEntry;

  const WriteEntryScreen({
    super.key,
    required this.date,
    required this.onSaveEntry,
  });

  @override
  State<WriteEntryScreen> createState() => _WriteEntryScreenState();
}

class _WriteEntryScreenState extends State<WriteEntryScreen> {
  final TextEditingController _textController = TextEditingController();

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _saveAndExit() {
    widget.onSaveEntry(_textController.text);
    Navigator.pop(context);
  }

  String _getDayName(int weekday) {
    const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    return days[weekday - 1];
  }

  String _formatTimeWithAMPM(DateTime date) {
    int hour = date.hour;
    int minute = date.minute;
    String period = hour >= 12 ? 'PM' : 'AM';

    if (hour > 12) {
      hour = hour - 12;
    } else if (hour == 0) {
      hour = 12;
    }

    return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')} $period';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF5A7C85),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.arrow_back,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  Text(
                    '${widget.date.month.toString().padLeft(2, '0')}/${widget.date.day.toString().padLeft(2, '0')}/${widget.date.year}',
                    style: TextStyle(
                      fontSize: MediaQuery.of(context).size.width > 600 ? 22 : 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  IconButton(
                    onPressed: _saveAndExit,
                    icon: const Icon(
                      Icons.save,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _getDayName(widget.date.weekday),
                          style: TextStyle(
                            fontSize: MediaQuery.of(context).size.width > 600 ? 20 : 18,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF2C5F66),
                          ),
                        ),
                        Text(
                          _formatTimeWithAMPM(DateTime.now()),
                          style: TextStyle(
                            fontSize: MediaQuery.of(context).size.width > 600 ? 20 : 18,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF2C5F66),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    Expanded(
                      child: TextField(
                        controller: _textController,
                        maxLines: null,
                        expands: true,
                        textAlignVertical: TextAlignVertical.top,
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          hintText: 'Start writing your diary entry...',
                          hintStyle: TextStyle(
                            color: Colors.grey,
                            fontSize: 16,
                          ),
                        ),
                        style: TextStyle(
                          fontSize: MediaQuery.of(context).size.width > 600 ? 18 : 16,
                          color: const Color(0xFF2C5F66),
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}