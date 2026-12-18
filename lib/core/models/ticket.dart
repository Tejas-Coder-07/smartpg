import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'read_helpers.dart';

enum TicketStatus { pending, inProgress, resolved }

extension TicketStatusLabels on TicketStatus {
  String get label => switch (this) {
        TicketStatus.pending => 'Open',
        TicketStatus.inProgress => 'In progress',
        TicketStatus.resolved => 'Resolved',
      };
}

const ticketCategories = {
  'plumbing': ('Plumbing', Icons.water_drop_outlined),
  'electrical': ('Electrical', Icons.electrical_services_rounded),
  'cleaning': ('Cleaning', Icons.cleaning_services_outlined),
  'furniture': ('Furniture', Icons.chair_outlined),
  'internet': ('Wi-Fi', Icons.wifi_rounded),
  'other': ('Other', Icons.help_outline_rounded),
};

/// Lives at /pgs/{pgId}/tickets/{ticketId} — maintenance/cleaning requests
/// (PRD Section 5, Facility & Support). Residents create tickets; Staff can
/// only move the status of tickets assigned to them; only a PG Admin can
/// assign or delete one.
class Ticket {
  const Ticket({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.status,
    required this.raisedBy,
    required this.raisedByName,
    this.roomNumber,
    this.assignedTo,
    this.assignedToName,
    required this.createdAt,
    this.resolvedAt,
  });

  final String id;
  final String title;
  final String description;
  final String category;
  final TicketStatus status;
  final String raisedBy; // uid
  final String raisedByName;
  final String? roomNumber;
  final String? assignedTo; // staff uid
  final String? assignedToName;
  final DateTime createdAt;
  final DateTime? resolvedAt;

  bool get isOpen => status != TicketStatus.resolved;

  IconData get icon => ticketCategories[category]?.$2 ?? Icons.build_outlined;
  String get categoryLabel => ticketCategories[category]?.$1 ?? 'Other';

  factory Ticket.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    return Ticket(
      id: doc.id,
      title: readString(data['title'], 'Untitled'),
      description: readString(data['description']),
      category: readString(data['category'], 'other'),
      status: readEnum(TicketStatus.values, data['status'], TicketStatus.pending),
      raisedBy: readString(data['raisedBy']),
      raisedByName: readString(data['raisedByName'], 'Someone'),
      roomNumber: readOptString(data['roomNumber']),
      assignedTo: readOptString(data['assignedTo']),
      assignedToName: readOptString(data['assignedToName']),
      createdAt: readTime(data['createdAt']) ?? DateTime.now(),
      resolvedAt: readTime(data['resolvedAt']),
    );
  }

  /// Newest first, open before resolved.
  static int compare(Ticket a, Ticket b) {
    if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
    return b.createdAt.compareTo(a.createdAt);
  }
}
