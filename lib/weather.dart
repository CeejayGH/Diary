import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:geolocator/geolocator.dart';

class WeatherScreen extends StatefulWidget {
  const WeatherScreen({Key? key}) : super(key: key);

  @override
  State<WeatherScreen> createState() => _WeatherScreenState();
}

class _WeatherScreenState extends State<WeatherScreen> {
  final TextEditingController _searchController = TextEditingController();
  String apiKey = 'd1a986f6a02dd2e7496ac5f546ea4094';
  
  Map<String, dynamic>? currentWeather;
  List<dynamic>? forecastData;
  bool isLoading = false;
  String locationName = '';
  bool isCurrentLocation = false;
  bool _isLocationEnabled = false;

  @override
  void initState() {
    super.initState();
    _checkLocationStatus();
    _getCurrentLocation();
  }

  Future<void> _checkLocationStatus() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    setState(() {
      _isLocationEnabled = serviceEnabled;
    });
  }

  Future<void> _getCurrentLocation() async {
    setState(() {
      isLoading = true;
    });

    try {
      // Check if location services are enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          isLoading = false;
          _isLocationEnabled = false;
        });
        _showErrorSnackBar('Please enable location services');
        return;
      }

      setState(() {
        _isLocationEnabled = true;
      });

      // Check location permissions
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            isLoading = false;
          });
          _showErrorSnackBar('Location permission denied');
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() {
          isLoading = false;
        });
        _showErrorSnackBar('Location permissions are permanently denied. Please enable in settings.');
        return;
      }

      // Get current position
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      // Fetch weather using coordinates
      await fetchWeatherByCoordinates(position.latitude, position.longitude);
      setState(() {
        isCurrentLocation = true;
      });
    } catch (e) {
      setState(() {
        isLoading = false;
      });
      _showErrorSnackBar('Error getting location: ${e.toString()}');
    }
  }

  Future<void> fetchWeatherByCoordinates(double lat, double lon) async {
    try {
      // Fetch current weather
      final currentResponse = await http.get(
        Uri.parse(
          'https://api.openweathermap.org/data/2.5/weather?lat=$lat&lon=$lon&appid=$apiKey&units=metric',
        ),
      );

      // Fetch 5-day forecast
      final forecastResponse = await http.get(
        Uri.parse(
          'https://api.openweathermap.org/data/2.5/forecast?lat=$lat&lon=$lon&appid=$apiKey&units=metric',
        ),
      );

      if (currentResponse.statusCode == 200 && forecastResponse.statusCode == 200) {
        setState(() {
          currentWeather = json.decode(currentResponse.body);
          final forecast = json.decode(forecastResponse.body);
          forecastData = processForecast(forecast['list']);
          locationName = currentWeather!['name'];
          isLoading = false;
        });
      } else {
        setState(() {
          isLoading = false;
        });
        _showErrorSnackBar('Failed to fetch weather data. Please try again.');
      }
    } catch (e) {
      setState(() {
        isLoading = false;
      });
      _showErrorSnackBar('Network error. Please check your connection.');
    }
  }

  Future<void> fetchWeatherData(String location) async {
    // Check location status before allowing search
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _showErrorSnackBar('Please enable location services to search');
      return;
    }

    if (location.trim().isEmpty) {
      _showErrorSnackBar('Please enter a location');
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      // Ensure location is in Philippines
      String searchLocation = location.contains(',') ? location : '$location,PH';
      
      // Fetch current weather
      final currentResponse = await http.get(
        Uri.parse(
          'https://api.openweathermap.org/data/2.5/weather?q=$searchLocation&appid=$apiKey&units=metric',
        ),
      );

      // Fetch 5-day forecast
      final forecastResponse = await http.get(
        Uri.parse(
          'https://api.openweathermap.org/data/2.5/forecast?q=$searchLocation&appid=$apiKey&units=metric',
        ),
      );

      if (currentResponse.statusCode == 200 && forecastResponse.statusCode == 200) {
        final currentData = json.decode(currentResponse.body);
        
        // Verify location is in Philippines
        if (currentData['sys']['country'] != 'PH') {
          setState(() {
            isLoading = false;
          });
          _showErrorSnackBar('Please search for locations within the Philippines only');
          return;
        }

        setState(() {
          currentWeather = currentData;
          final forecast = json.decode(forecastResponse.body);
          forecastData = processForecast(forecast['list']);
          locationName = currentWeather!['name'];
          isCurrentLocation = false;
          isLoading = false;
        });
        Navigator.pop(context); // Close search dialog
      } else {
        setState(() {
          isLoading = false;
        });
        _showErrorSnackBar('Location not found in the Philippines. Try: "City Name" or "Barangay, City"');
      }
    } catch (e) {
      setState(() {
        isLoading = false;
      });
      _showErrorSnackBar('Error searching location. Please try again.');
    }
  }

  void _showSearchDialog() async {
    // Check location status before showing search dialog
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _showErrorSnackBar('Please enable location services to search for weather');
      return;
    }

    _searchController.clear();

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF7DBCC3),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Search Location',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Enter city, municipality, or barangay',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.white70,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _searchController,
                style: const TextStyle(color: Color(0xFF4A6B6B)),
                decoration: InputDecoration(
                  hintText: 'e.g., Baguio or San Jose, Manila',
                  hintStyle: TextStyle(
                    color: const Color(0xFF4A6B6B).withOpacity(0.5),
                    fontSize: 14,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: BorderSide.none,
                  ),
                  prefixIcon: const Icon(
                    Icons.search,
                    color: Color(0xFF4A6B6B),
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(
                            Icons.clear,
                            color: Color(0xFF4A6B6B),
                          ),
                          onPressed: () {
                            setState(() {
                              _searchController.clear();
                            });
                          },
                        )
                      : null,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                ),
                onSubmitted: (value) {
                  if (value.isNotEmpty) {
                    fetchWeatherData(value);
                  }
                },
                textInputAction: TextInputAction.search,
                autofocus: true,
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF4A6B6B).withOpacity(0.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline,
                      color: Colors.white,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Search works for all Philippine cities, municipalities, and barangays',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.white.withOpacity(0.9),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                    ),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(fontSize: 16),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: isLoading
                        ? null
                        : () {
                            if (_searchController.text.isNotEmpty) {
                              fetchWeatherData(_searchController.text);
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4A6B6B),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 2,
                    ),
                    child: isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : const Text(
                            'Search',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red.shade400,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        margin: const EdgeInsets.all(10),
      ),
    );
  }

  List<dynamic> processForecast(List<dynamic> list) {
    Map<String, dynamic> dailyForecasts = {};
    
    // Get today's date
    DateTime now = DateTime.now();
    String today = "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
    
    for (var item in list) {
      // SAFETY CHECK: Ensure item has required structure
      if (item is! Map<String, dynamic> || 
          !item.containsKey('dt_txt') || 
          !item.containsKey('weather') ||
          item['weather'] is! List ||
          item['weather'].isEmpty) {
        continue;
      }
      
      String date = item['dt_txt'].split(' ')[0];
      
      // Skip today's forecast and only get future days
      if (date != today && !dailyForecasts.containsKey(date)) {
        dailyForecasts[date] = item;
      }
      
      // Stop when we have 3 days of forecast
      if (dailyForecasts.length >= 3) {
        break;
      }
    }
    
    // SAFETY CHECK: Ensure we return at least an empty list
    return dailyForecasts.values.toList();
  }

  String getWeatherIcon(String main, [int? dt]) {
    bool isDayTime = true;
    
    // Determine if it's day or night using the timestamp (dt)
    if (dt != null) {
      DateTime dateTime = DateTime.fromMillisecondsSinceEpoch(dt * 1000);
      int hour = dateTime.hour;
      isDayTime = hour >= 6 && hour < 18; // 6 AM to 6 PM is daytime
    }

    switch (main.toLowerCase()) {
      case 'clear':
        return isDayTime ? '☀️' : '🌙'; // Sun for day, moon for night
      case 'clouds':
        return isDayTime ? '⛅' : '☁️'; // Partly cloudy for day, cloud for night
      case 'rain':
        return '🌧️';
      case 'drizzle':
        return '🌦️';
      case 'thunderstorm':
        return '⛈️';
      case 'snow':
        return '❄️';
      case 'mist':
      case 'fog':
      case 'haze':
      case 'smoke':
      case 'dust':
      case 'sand':
      case 'ash':
      case 'squall':
      case 'tornado':
        return '🌫️';
      default:
        return isDayTime ? '🌤️' : '☁️';
    }
  }

  String getDayName(String dateStr) {
    try {
      DateTime date = DateTime.parse(dateStr);
      DateTime now = DateTime.now();
      
      if (date.year == now.year && date.month == now.month && date.day == now.day) {
        return 'Today';
      } else if (date.year == now.year && date.month == now.month && date.day == now.day + 1) {
        return 'Tomorrow';
      } else {
        List<String> days = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
        return days[date.weekday % 7]; // SAFETY: Ensure index is within bounds
      }
    } catch (e) {
      return 'Unknown';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        height: MediaQuery.of(context).size.height,
        color: const Color(0xFF7DBCC3),
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF4A6B6B),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 5,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.my_location, color: Colors.white, size: 22),
                      onPressed: isLoading ? null : _getCurrentLocation,
                      tooltip: 'Get current location',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                    const Text(
                      'WEATHER',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 1.5,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.search, color: Colors.white, size: 22),
                      onPressed: _showSearchDialog,
                      tooltip: 'Search location',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ),

              // Main Content - Made scrollable
              Expanded(
                child: isLoading
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 3,
                            ),
                            SizedBox(height: 12),
                            Text(
                              'Loading weather data...',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      )
                    : currentWeather == null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.cloud_off,
                                    size: 50,
                                    color: Colors.white70,
                                  ),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'No weather data available',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Please enable location or search',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 20),
                                  ElevatedButton.icon(
                                    onPressed: _getCurrentLocation,
                                    icon: const Icon(Icons.my_location, size: 16),
                                    label: const Text('Get My Location', style: TextStyle(fontSize: 14)),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: const Color(0xFF4A6B6B),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                        vertical: 10,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(30),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Column(
                              children: [
                                // Location section
                                Padding(
                                  padding: const EdgeInsets.only(top: 12, left: 16, right: 16),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      if (isCurrentLocation)
                                        const Padding(
                                          padding: EdgeInsets.only(right: 6),
                                          child: Icon(
                                            Icons.my_location,
                                            color: Colors.white,
                                            size: 16,
                                          ),
                                        ),
                                      Flexible(
                                        child: Text(
                                          locationName,
                                          style: const TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                          textAlign: TextAlign.center,
                                          overflow: TextOverflow.ellipsis,
                                          maxLines: 1,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (isCurrentLocation)
                                  const Padding(
                                    padding: EdgeInsets.only(top: 2),
                                    child: Text(
                                      'Current Location',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Colors.white70,
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 12),

                                // Weather Icon and Temperature - WITH SAFETY CHECKS
                                Text(
                                  getWeatherIcon(
                                    currentWeather?['weather']?[0]?['main']?.toString() ?? 'clear',
                                    currentWeather?['dt'],
                                  ),
                                  style: const TextStyle(fontSize: 70),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  '${(currentWeather?['main']?['temp'] ?? 0).round()}°C',
                                  style: const TextStyle(
                                    fontSize: 36,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 20),
                                  child: Text(
                                    (currentWeather?['weather']?[0]?['description']?.toString() ?? 'Unknown').toUpperCase(),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: Colors.white,
                                      letterSpacing: 0.5,
                                    ),
                                    textAlign: TextAlign.center,
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // Weather Details - WITH SAFETY CHECKS
                                Container(
                                  margin: const EdgeInsets.symmetric(horizontal: 16),
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF4A6B6B).withOpacity(0.7),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                                    children: [
                                      Expanded(
                                        child: _buildWeatherDetail('💧', '${currentWeather?['main']?['humidity'] ?? 0}%', 'Humidity'),
                                      ),
                                      Container(
                                        height: 30,
                                        width: 1,
                                        color: Colors.white24,
                                      ),
                                      Expanded(
                                        child: _buildWeatherDetail('🌡️', '${((currentWeather?['main']?['feels_like'] ?? 0) as num).round()}°', 'Feels Like'),
                                      ),
                                      Container(
                                        height: 30,
                                        width: 1,
                                        color: Colors.white24,
                                      ),
                                      Expanded(
                                        child: _buildWeatherDetail('💨', '${((currentWeather?['wind']?['speed'] ?? 0) * 3.6).round()} km/h', 'Wind'),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // Next Forecast - FIXED WITH COMPLETE SAFETY CHECKS
                                Container(
                                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF4A6B6B).withOpacity(0.7),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Next 3 Days Forecast',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      // SAFE FORECAST DISPLAY
                                      if (forecastData != null && forecastData!.isNotEmpty)
                                        Column(
                                          children: forecastData!.asMap().entries.map((entry) {
                                            final index = entry.key;
                                            final forecast = entry.value;
                                            
                                            // SAFETY CHECK: Ensure forecast has required data
                                            if (forecast is! Map<String, dynamic> ||
                                                !forecast.containsKey('dt_txt') ||
                                                !forecast.containsKey('weather') ||
                                                forecast['weather'] is! List ||
                                                forecast['weather'].isEmpty ||
                                                !forecast.containsKey('main')) {
                                              return Container(
                                                margin: EdgeInsets.only(
                                                  top: index == 0 ? 0 : 8,
                                                  bottom: index == forecastData!.length - 1 ? 0 : 8,
                                                ),
                                                child: const Text(
                                                  'Forecast data unavailable',
                                                  style: TextStyle(
                                                    color: Colors.white70,
                                                    fontSize: 14,
                                                  ),
                                                ),
                                              );
                                            }
                                            
                                            return Container(
                                              margin: EdgeInsets.only(
                                                top: index == 0 ? 0 : 8,
                                                bottom: index == forecastData!.length - 1 ? 0 : 8,
                                              ),
                                              child: Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Expanded(
                                                    flex: 4,
                                                    child: Text(
                                                      getDayName(forecast['dt_txt']),
                                                      style: const TextStyle(
                                                        fontSize: 14,
                                                        color: Colors.white,
                                                        fontWeight: FontWeight.w500,
                                                      ),
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  Expanded(
                                                    flex: 2,
                                                    child: Center(
                                                      child: Text(
                                                        getWeatherIcon(
                                                          forecast['weather'][0]['main']?.toString() ?? 'clear',
                                                          forecast['dt'],
                                                        ),
                                                        style: const TextStyle(fontSize: 24),
                                                      ),
                                                    ),
                                                  ),
                                                  Expanded(
                                                    flex: 3,
                                                    child: Text(
                                                      '${((forecast['main']['temp'] ?? 0) as num).round()}°C',
                                                      style: const TextStyle(
                                                        fontSize: 14,
                                                        color: Colors.white,
                                                        fontWeight: FontWeight.w500,
                                                      ),
                                                      textAlign: TextAlign.end,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            );
                                          }).toList(),
                                        )
                                      else
                                        const Padding(
                                          padding: EdgeInsets.symmetric(vertical: 20),
                                          child: Text(
                                            'No forecast data available',
                                            style: TextStyle(
                                              color: Colors.white70,
                                              fontSize: 14,
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),

                                // Bottom spacing
                                const SizedBox(height: 20),
                              ],
                            ),
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWeatherDetail(String emoji, String value, String label) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 16)),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                value,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 9,
            color: Colors.white70,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}