/// Authenticated user profile returned by `/auth/register` and `/auth/me`.
class User {
  const User({
    required this.id,
    required this.email,
    this.weightKg,
    this.heightCm,
    this.age,
    this.goal,
  });

  final int id;
  final String email;
  final double? weightKg;
  final double? heightCm;
  final int? age;
  final String? goal;

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: (json['id'] as num).toInt(),
      email: json['email'] as String,
      weightKg: (json['weight_kg'] as num?)?.toDouble(),
      heightCm: (json['height_cm'] as num?)?.toDouble(),
      age: (json['age'] as num?)?.toInt(),
      goal: json['goal'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'email': email,
      'weight_kg': weightKg,
      'height_cm': heightCm,
      'age': age,
      'goal': goal,
    };
  }

  User copyWith({
    int? id,
    String? email,
    double? weightKg,
    double? heightCm,
    int? age,
    String? goal,
  }) {
    return User(
      id: id ?? this.id,
      email: email ?? this.email,
      weightKg: weightKg ?? this.weightKg,
      heightCm: heightCm ?? this.heightCm,
      age: age ?? this.age,
      goal: goal ?? this.goal,
    );
  }
}

/// Request payload for `PATCH /auth/me`.
class UserProfileUpdate {
  const UserProfileUpdate({this.weightKg, this.heightCm, this.age, this.goal});

  final double? weightKg;
  final double? heightCm;
  final int? age;
  final String? goal;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (weightKg != null) 'weight_kg': weightKg,
      if (heightCm != null) 'height_cm': heightCm,
      if (age != null) 'age': age,
      if (goal != null) 'goal': goal,
    };
  }
}

/// Bearer token response returned by `POST /auth/login`.
class AuthToken {
  const AuthToken({required this.accessToken, this.tokenType = 'bearer'});

  final String accessToken;
  final String tokenType;

  factory AuthToken.fromJson(Map<String, dynamic> json) {
    return AuthToken(
      accessToken: json['access_token'] as String,
      tokenType: (json['token_type'] as String?) ?? 'bearer',
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'access_token': accessToken,
      'token_type': tokenType,
    };
  }
}
