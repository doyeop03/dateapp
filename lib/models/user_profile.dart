class UserProfile {
  final String id;
  final String phoneNumber;
  final String nickname;
  final String? email;
  final String? profileImageUrl;
  final int age;
  final String gender;
  final String bio;
  final bool isProfileComplete;
  final DateTime? createdAt;

  UserProfile({
    required this.id,
    required this.phoneNumber,
    this.nickname = '',
    this.email,
    this.profileImageUrl,
    this.age = 0,
    this.gender = '',
    this.bio = '',
    this.isProfileComplete = false,
    this.createdAt,
  });

  UserProfile copyWith({
    String? id,
    String? phoneNumber,
    String? nickname,
    String? email,
    String? profileImageUrl,
    int? age,
    String? gender,
    String? bio,
    bool? isProfileComplete,
    DateTime? createdAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      nickname: nickname ?? this.nickname,
      email: email ?? this.email,
      profileImageUrl: profileImageUrl ?? this.profileImageUrl,
      age: age ?? this.age,
      gender: gender ?? this.gender,
      bio: bio ?? this.bio,
      isProfileComplete: isProfileComplete ?? this.isProfileComplete,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'phoneNumber': phoneNumber,
      'nickname': nickname,
      'email': email,
      'profileImageUrl': profileImageUrl,
      'age': age,
      'gender': gender,
      'bio': bio,
      'isProfileComplete': isProfileComplete,
      'createdAt': createdAt?.toIso8601String(),
    };
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] ?? '',
      phoneNumber: json['phoneNumber'] ?? '',
      nickname: json['nickname'] ?? '',
      email: json['email'],
      profileImageUrl: json['profileImageUrl'],
      age: json['age'] ?? 0,
      gender: json['gender'] ?? '',
      bio: json['bio'] ?? '',
      isProfileComplete: json['isProfileComplete'] ?? false,
      createdAt: json['createdAt'] != null ? DateTime.parse(json['createdAt']) : null,
    );
  }
}
