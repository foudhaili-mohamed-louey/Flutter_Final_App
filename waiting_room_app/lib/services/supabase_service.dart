import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/client.dart';
import '../models/waiting_room.dart';
import '../models/message.dart';
import '../models/medical_form.dart';
// sqlite_service not required here; keep supabase import once

class SupabaseService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // ========== MESSAGES ==========

  Future<void> insertMessage(Message message) async {
    try {
      await _supabase.from('messages').insert(message.toJson());
    } catch (e) {
      throw Exception('Erreur lors de l\'envoi du message: $e');
    }
  }

  /// Stream messages for a specific waiting room. Caller should listen and cancel.
  Stream<Message> streamMessagesForWaitingRoom(String waitingRoomId) {
    final dynamicStream = _supabase
        .from('messages')
        .stream(primaryKey: ['id']).eq('waiting_room_id', waitingRoomId);

    return (dynamicStream).asyncExpand((dynamic batch) async* {
      if (batch is List) {
        for (final item in batch) {
          if (item is Map<String, dynamic>) {
            yield Message.fromJson(item);
          }
        }
      }
    });
  }

  // ========== MEDICAL FORMS ==========

  Future<MedicalForm?> getMedicalForm(String clientId) async {
    try {
      final response = await _supabase
          .from('medical_forms')
          .select()
          .eq('client_id', clientId)
          .maybeSingle();
      if (response == null) return null;
      return MedicalForm.fromJson(response);
    } catch (e) {
      throw Exception('Erreur lors de la récupération du formulaire: $e');
    }
  }

  Future<void> upsertMedicalForm(MedicalForm form) async {
    try {
      final payload = {
        'client_id': form.clientId,
        'name': form.name,
        'type_of_blood': form.typeOfBlood,
        'allergie': form.allergie,
        'date_de_naissance':
            form.dateDeNaissance?.toIso8601String().split('T')[0],
      };

      await _supabase.from('medical_forms').upsert(payload);
    } catch (e) {
      throw Exception('Erreur lors de l\'enregistrement du formulaire: $e');
    }
  }

  Future<List<MedicalForm>> fetchMedicalForms() async {
    try {
      final response = await _supabase
          .from('medical_forms')
          .select()
          .order('created_at', ascending: false);
      return (response as List)
          .map((e) => MedicalForm.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw Exception('Erreur lors de la récupération des medical_forms: $e');
    }
  }

  // ========== WAITING ROOMS ==========

  Future<List<WaitingRoom>> fetchWaitingRooms() async {
    try {
      final response =
          await _supabase.from('waiting_rooms').select().order('name');

      return (response as List)
          .map((json) => WaitingRoom.fromJson(json))
          .toList();
    } catch (e) {
      throw Exception('Erreur lors de la récupération des salles: $e');
    }
  }

  Future<WaitingRoom?> fetchWaitingRoomById(String id) async {
    try {
      final response =
          await _supabase.from('waiting_rooms').select().eq('id', id).single();

      return WaitingRoom.fromJson(response);
    } catch (e) {
      return null;
    }
  }

  // ========== CLIENTS ==========

  Future<List<Client>> fetchClients() async {
    try {
      final response = await _supabase
          .from('clients')
          .select()
          .order('created_at', ascending: false);

      return (response as List).map((json) => Client.fromJson(json)).toList();
    } catch (e) {
      throw Exception('Erreur lors de la récupération des clients: $e');
    }
  }

  Future<void> addClient(Client client) async {
    try {
      await _supabase.from('clients').insert(client.toJson());
    } catch (e) {
      throw Exception('Erreur lors de l\'ajout du client: $e');
    }
  }

  Future<void> updateClient(Client client) async {
    try {
      await _supabase
          .from('clients')
          .update(client.toJson())
          .eq('id', client.id);
    } catch (e) {
      throw Exception('Erreur lors de la modification du client: $e');
    }
  }

  Future<void> deleteClient(String id) async {
    try {
      await _supabase.from('clients').delete().eq('id', id);
    } catch (e) {
      throw Exception('Erreur lors de la suppression du client: $e');
    }
  }

  // Vérifier si un client existe déjà
  Future<bool> clientExists(String id) async {
    try {
      final response = await _supabase
          .from('clients')
          .select('id')
          .eq('id', id)
          .maybeSingle();

      return response != null;
    } catch (e) {
      return false;
    }
  }

  // Ajouter une waiting room
  Future<void> addWaitingRoom(WaitingRoom room) async {
    try {
      await _supabase.from('waiting_rooms').insert(room.toJson());
    } catch (e) {
      throw Exception('Erreur lors de l\'ajout de la waiting room: $e');
    }
  }
}
