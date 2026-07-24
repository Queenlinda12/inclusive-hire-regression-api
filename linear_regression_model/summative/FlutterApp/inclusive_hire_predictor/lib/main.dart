import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

// TODO: replace with your deployed Render URL once Task 2 is deployed,
// e.g. "https://inclusive-hire-salary-api.onrender.com"
const String apiBaseUrl = "https://REPLACE_WITH_RENDER_URL.onrender.com";

class Choice {
  final String value;
  final String label;
  const Choice(this.value, this.label);
}

const List<Choice> educationLevels = [
  Choice("0", "Less than high school"),
  Choice("1", "High school graduate"),
  Choice("2", "Some college / Associate's degree"),
  Choice("3", "Bachelor's degree"),
  Choice("4", "Graduate / professional degree"),
];

const List<Choice> disabilityOptions = [
  Choice("0", "No disability"),
  Choice("1", "Has a disability"),
];

const List<Choice> accommodationTypes = [
  Choice("None", "None"),
  Choice("Hearing", "Hearing"),
  Choice("Vision", "Vision"),
  Choice("Ambulatory", "Ambulatory"),
  Choice("Cognitive", "Cognitive"),
  Choice("SelfCare_IndependentLiving", "Self-care / Independent living"),
  Choice("Multiple", "Multiple"),
];

const List<Choice> employmentTypes = [
  Choice("Private_for_profit", "Private (for-profit)"),
  Choice("Private_nonprofit", "Private (non-profit)"),
  Choice("Local_government", "Local government"),
  Choice("State_government", "State government"),
  Choice("Federal_government", "Federal government"),
  Choice("Self_employed_inc", "Self-employed (incorporated)"),
  Choice("Self_employed_not_inc", "Self-employed (not incorporated)"),
  Choice("Without_pay_family_business", "Unpaid family business"),
];

const List<Choice> industrySectors = [
  Choice("Agriculture_Forestry_Fishing", "Agriculture, Forestry & Fishing"),
  Choice("Mining_Extraction", "Mining & Extraction"),
  Choice("Utilities", "Utilities"),
  Choice("Construction", "Construction"),
  Choice("Manufacturing", "Manufacturing"),
  Choice("Wholesale_Trade", "Wholesale Trade"),
  Choice("Retail_Trade", "Retail Trade"),
  Choice("Transportation_Warehousing", "Transportation & Warehousing"),
  Choice("Information", "Information"),
  Choice("Finance_Insurance", "Finance & Insurance"),
  Choice("Real_Estate", "Real Estate"),
  Choice("Professional_Scientific_Technical", "Professional, Scientific & Technical"),
  Choice("Management_of_Companies", "Management of Companies"),
  Choice("Administrative_Support_Waste_Mgmt", "Administrative Support & Waste Mgmt"),
  Choice("Educational_Services", "Educational Services"),
  Choice("Health_Care_Social_Assistance", "Health Care & Social Assistance"),
  Choice("Arts_Entertainment_Recreation", "Arts, Entertainment & Recreation"),
  Choice("Accommodation_Food_Services", "Accommodation & Food Services"),
  Choice("Other_Services", "Other Services"),
  Choice("Public_Administration", "Public Administration"),
  Choice("Other_Not_Classified", "Other / Not Classified"),
];

const List<Choice> workLocations = [
  Choice("On-Field", "On-Field (on-site)"),
  Choice("Remote", "Remote"),
];

void main() {
  runApp(const InclusiveHirePredictorApp());
}

class InclusiveHirePredictorApp extends StatelessWidget {
  const InclusiveHirePredictorApp({super.key});

  @override
  Widget build(BuildContext context) {
    final seed = const Color(0xFF2E7D6B);
    return MaterialApp(
      title: 'Inclusive Hire — Salary Predictor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: seed),
        useMaterial3: true,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: seed.withValues(alpha: 0.04),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
      ),
      home: const PredictorPage(),
    );
  }
}

class PredictorPage extends StatefulWidget {
  const PredictorPage({super.key});

  @override
  State<PredictorPage> createState() => _PredictorPageState();
}

class _PredictorPageState extends State<PredictorPage> {
  final _formKey = GlobalKey<FormState>();

  final _experienceYearsController = TextEditingController();
  final _weeklyHoursController = TextEditingController();
  final _weeksWorkedController = TextEditingController();

  String? _educationLevel;
  String? _disabilityStatus;
  String? _accommodationType;
  String? _employmentType;
  String? _industrySector;
  String _workLocation = "On-Field";

  bool _isLoading = false;
  String? _resultText;
  String? _errorText;

  @override
  void dispose() {
    _experienceYearsController.dispose();
    _weeklyHoursController.dispose();
    _weeksWorkedController.dispose();
    super.dispose();
  }

  String? _requiredNumberValidator(
    String? value, {
    required double min,
    required double max,
    required String label,
  }) {
    if (value == null || value.trim().isEmpty) {
      return '$label is required';
    }
    final parsed = double.tryParse(value.trim());
    if (parsed == null) {
      return '$label must be a number';
    }
    if (parsed < min || parsed > max) {
      return '$label must be between $min and $max';
    }
    return null;
  }

  Future<void> _submitPrediction() async {
    setState(() {
      _resultText = null;
      _errorText = null;
    });

    if (!_formKey.currentState!.validate()) {
      setState(() {
        _errorText = "Please fix the highlighted fields before predicting.";
      });
      return;
    }

    setState(() {
      _isLoading = true;
    });

    final body = {
      "experience_years": double.parse(_experienceYearsController.text.trim()),
      "education_level": int.parse(_educationLevel!),
      "weekly_hours": double.parse(_weeklyHoursController.text.trim()),
      "weeks_worked": double.parse(_weeksWorkedController.text.trim()),
      "disability_status": int.parse(_disabilityStatus!),
      "accommodation_type": _accommodationType,
      "employment_type": _employmentType,
      "industry_sector": _industrySector,
      "work_location": _workLocation,
    };

    try {
      final response = await http
          .post(
            Uri.parse('$apiBaseUrl/predict'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final salary = decoded['predicted_salary'];
        setState(() {
          _resultText = (salary as num).toStringAsFixed(2);
        });
      } else {
        String message = "Request failed (status ${response.statusCode}).";
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map && decoded['detail'] != null) {
            message = "Invalid input: ${decoded['detail']}";
          }
        } catch (_) {
          // keep default message
        }
        setState(() {
          _errorText = message;
        });
      }
    } catch (e) {
      setState(() {
        _errorText =
            "Could not reach the prediction service. Check your connection or the API URL. ($e)";
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  InputDecoration _decoration(String label, String helper, IconData icon) {
    return InputDecoration(
      labelText: label,
      helperText: helper,
      helperMaxLines: 3,
      prefixIcon: Icon(icon),
    );
  }

  Widget _dropdown({
    required String label,
    required String helper,
    required IconData icon,
    required String? value,
    required List<Choice> choices,
    required void Function(String?) onChanged,
    bool required = true,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      menuMaxHeight: 420,
      decoration: _decoration(label, helper, icon),
      items: choices
          .map((c) => DropdownMenuItem(value: c.value, child: Text(c.label, overflow: TextOverflow.ellipsis)))
          .toList(),
      onChanged: onChanged,
      validator: required ? (v) => v == null ? '$label is required' : null : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              expandedHeight: 150,
              backgroundColor: theme.colorScheme.primary,
              flexibleSpace: FlexibleSpaceBar(
                titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
                title: const Text(
                  'Inclusive Hire',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                background: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        theme.colorScheme.primary,
                        theme.colorScheme.primaryContainer,
                      ],
                    ),
                  ),
                  child: const Align(
                    alignment: Alignment.bottomRight,
                    child: Padding(
                      padding: EdgeInsets.only(right: 16, bottom: 16),
                      child: Icon(
                        Icons.volunteer_activism,
                        size: 64,
                        color: Colors.white24,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Card(
                        elevation: 0,
                        color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.4),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        child: const Padding(
                          padding: EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Icon(Icons.insights, size: 28),
                              SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Fair Salary Estimator — fill in the job details below to '
                                  'get a data-grounded expected salary.',
                                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: _experienceYearsController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: _decoration(
                          'Years of experience',
                          'Numeric, 0–64',
                          Icons.timeline,
                        ),
                        validator: (v) => _requiredNumberValidator(
                          v,
                          min: 0,
                          max: 64,
                          label: 'Years of experience',
                        ),
                      ),
                      const SizedBox(height: 14),
                      _dropdown(
                        label: 'Education level',
                        helper: 'Highest level of education completed',
                        icon: Icons.school,
                        value: _educationLevel,
                        choices: educationLevels,
                        onChanged: (v) => setState(() => _educationLevel = v),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _weeklyHoursController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: _decoration(
                          'Weekly hours worked',
                          'Numeric, 1–99',
                          Icons.schedule,
                        ),
                        validator: (v) => _requiredNumberValidator(
                          v,
                          min: 1,
                          max: 99,
                          label: 'Weekly hours worked',
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _weeksWorkedController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: _decoration(
                          'Weeks worked per year',
                          'Numeric, 1–52',
                          Icons.event_available,
                        ),
                        validator: (v) => _requiredNumberValidator(
                          v,
                          min: 1,
                          max: 52,
                          label: 'Weeks worked per year',
                        ),
                      ),
                      const SizedBox(height: 14),
                      _dropdown(
                        label: 'Disability status',
                        helper: 'Does the job seeker have a disability?',
                        icon: Icons.accessible,
                        value: _disabilityStatus,
                        choices: disabilityOptions,
                        onChanged: (v) => setState(() => _disabilityStatus = v),
                      ),
                      const SizedBox(height: 14),
                      _dropdown(
                        label: 'Accommodation type',
                        helper: 'Primary accommodation/support need, if any',
                        icon: Icons.support_agent,
                        value: _accommodationType,
                        choices: accommodationTypes,
                        onChanged: (v) => setState(() => _accommodationType = v),
                      ),
                      const SizedBox(height: 14),
                      _dropdown(
                        label: 'Employment type',
                        helper: 'Class of worker / employment arrangement',
                        icon: Icons.business_center,
                        value: _employmentType,
                        choices: employmentTypes,
                        onChanged: (v) => setState(() => _employmentType = v),
                      ),
                      const SizedBox(height: 14),
                      _dropdown(
                        label: 'Industry sector',
                        helper: 'Broad industry sector of the job',
                        icon: Icons.apartment,
                        value: _industrySector,
                        choices: industrySectors,
                        onChanged: (v) => setState(() => _industrySector = v),
                      ),
                      const SizedBox(height: 14),
                      _dropdown(
                        label: 'Work location',
                        helper: 'Is the role Remote or On-Field (on-site)?',
                        icon: Icons.home_work,
                        value: _workLocation,
                        choices: workLocations,
                        onChanged: (v) => setState(() => _workLocation = v ?? "On-Field"),
                      ),
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        onPressed: _isLoading ? null : _submitPrediction,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: _isLoading
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.calculate),
                        label: Text(
                          _isLoading ? 'Predicting…' : 'Predict',
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (_resultText != null)
                        Card(
                          elevation: 0,
                          color: Colors.green.withValues(alpha: 0.12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(color: Colors.green.shade400),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Row(
                              children: [
                                const Icon(Icons.check_circle, color: Colors.green, size: 32),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Estimated fair annual salary',
                                        style: TextStyle(fontSize: 13, color: Colors.black54),
                                      ),
                                      Text(
                                        '\$$_resultText',
                                        style: const TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.green,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (_errorText != null)
                        Card(
                          elevation: 0,
                          color: Colors.red.withValues(alpha: 0.1),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(color: Colors.red.shade300),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.error_outline, color: Colors.red),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    _errorText!,
                                    style: const TextStyle(color: Colors.red),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
