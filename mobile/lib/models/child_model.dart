class ChildProfile {
  const ChildProfile({
    required this.childId,
    required this.name,
    required this.age,
    required this.avatar,
    this.dateOfBirth,
    this.totalStars = 0,
    this.badges = const [],
    this.completedStages = const [],
    this.datasetConsent = false,
    this.dailyGoal = 3,
    this.createdAt,
  });

  final String childId;
  final String name;
  final int age;
  final String avatar; // mascot key, e.g. "monkey"
  final String? dateOfBirth;
  final int totalStars;
  final List<String> badges;
  final List<String> completedStages;
  final bool datasetConsent;
  final int dailyGoal;
  final DateTime? createdAt;

  int get level => 1 + completedStages.length;

  ChildProfile copyWith({String? name, int? age, String? avatar, String? dateOfBirth, int? dailyGoal}) => ChildProfile(
        childId: childId,
        name: name ?? this.name,
        age: age ?? this.age,
        avatar: avatar ?? this.avatar,
        dateOfBirth: dateOfBirth ?? this.dateOfBirth,
        totalStars: totalStars,
        badges: badges,
        completedStages: completedStages,
        datasetConsent: datasetConsent,
        dailyGoal: dailyGoal ?? this.dailyGoal,
        createdAt: createdAt,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'age': age,
        'avatar': avatar,
        'dateOfBirth': dateOfBirth,
        'totalStars': totalStars,
        'badges': badges,
        'completedStages': completedStages,
        'datasetConsent': datasetConsent,
        'dailyGoal': dailyGoal,
      };

  factory ChildProfile.fromMap(String id, Map<String, dynamic> m) => ChildProfile(
        childId: id,
        name: (m['name'] ?? '') as String,
        age: ((m['age'] ?? 6) as num).toInt(),
        avatar: (m['avatar'] ?? 'monkey') as String,
        dateOfBirth: m['dateOfBirth'] as String?,
        totalStars: ((m['totalStars'] ?? 0) as num).toInt(),
        badges: List<String>.from((m['badges'] ?? const []) as List),
        completedStages: List<String>.from((m['completedStages'] ?? const []) as List),
        datasetConsent: (m['datasetConsent'] ?? false) as bool,
        dailyGoal: ((m['dailyGoal'] ?? 3) as num).toInt(),
        createdAt: m['createdAt'] is DateTime ? m['createdAt'] as DateTime : null,
      );
}
