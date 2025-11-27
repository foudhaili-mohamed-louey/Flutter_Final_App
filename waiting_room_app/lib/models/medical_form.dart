class MedicalForm {
  final String id;
  final String name;
  final String? typeOfBlood;
  final String? allergie;
  final DateTime? dateDeNaissance;
  final String clientId;

  MedicalForm({
    required this.id,
    required this.name,
    this.typeOfBlood,
    this.allergie,
    this.dateDeNaissance,
    required this.clientId,
  });

  factory MedicalForm.fromJson(Map<String, dynamic> json) {
    return MedicalForm(
      id: json['id'],
      name: json['name'],
      typeOfBlood: json['type_of_blood'],
      allergie: json['allergie'],
      dateDeNaissance: json['date_de_naissance'] != null
          ? DateTime.parse(json['date_de_naissance'])
          : null,
      clientId: json['client_id'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type_of_blood': typeOfBlood,
      'allergie': allergie,
      'date_de_naissance': dateDeNaissance?.toIso8601String().split('T')[0],
      'client_id': clientId,
    };
  }

  factory MedicalForm.fromMap(Map<String, dynamic> map) {
    return MedicalForm(
      id: map['id'],
      name: map['name'],
      typeOfBlood: map['type_of_blood'],
      allergie: map['allergie'],
      dateDeNaissance: map['date_de_naissance'] != null
          ? DateTime.parse(map['date_de_naissance'])
          : null,
      clientId: map['client_id'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'type_of_blood': typeOfBlood,
      'allergie': allergie,
      'date_de_naissance': dateDeNaissance?.toIso8601String().split('T')[0],
      'client_id': clientId,
    };
  }
}
