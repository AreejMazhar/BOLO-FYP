class ParentProfile {
  const ParentProfile({
    required this.uid,
    required this.parentName,
    required this.email,
    this.languagePreference = 'en',
    this.activeChildId,
    this.onboardingComplete = false,
  });

  final String uid;
  final String parentName;
  final String email;
  final String languagePreference; // en | ur
  final String? activeChildId;
  final bool onboardingComplete;

  ParentProfile copyWith({String? parentName, String? languagePreference, String? activeChildId}) => ParentProfile(
        uid: uid,
        parentName: parentName ?? this.parentName,
        email: email,
        languagePreference: languagePreference ?? this.languagePreference,
        activeChildId: activeChildId ?? this.activeChildId,
        onboardingComplete: onboardingComplete,
      );

  Map<String, dynamic> toMap() => {
        'parentName': parentName,
        'email': email,
        'languagePreference': languagePreference,
        'activeChildId': activeChildId,
        'onboardingComplete': onboardingComplete,
      };

  factory ParentProfile.fromMap(String uid, Map<String, dynamic> m) => ParentProfile(
        uid: uid,
        parentName: (m['parentName'] ?? '') as String,
        email: (m['email'] ?? '') as String,
        languagePreference: (m['languagePreference'] ?? 'en') as String,
        activeChildId: m['activeChildId'] as String?,
        onboardingComplete: (m['onboardingComplete'] ?? false) as bool,
      );
}
