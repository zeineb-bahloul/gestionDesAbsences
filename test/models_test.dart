import 'package:flutter_test/flutter_test.dart';
import 'package:workshop2/core/router/auth_redirect.dart';
import 'package:workshop2/core/utils/dates.dart';
import 'package:workshop2/models/app_notification.dart';
import 'package:workshop2/models/attendance.dart';
import 'package:workshop2/models/complaint.dart';
import 'package:workshop2/models/session.dart';
import 'package:workshop2/models/user_role.dart';
import 'package:workshop2/widgets/role_shell.dart';

void main() {
  group('AttendanceStatus', () {
    test('lit les valeurs PostgreSQL', () {
      expect(AttendanceStatus.parse('late'), AttendanceStatus.lateArrival);
      expect(
        AttendanceStatus.parse('pending_validation'),
        AttendanceStatus.pendingValidation,
      );
      expect(AttendanceStatus.tryParse('inconnu'), isNull);
    });

    test('le retard est un statut à part', () {
      expect(AttendanceStatus.lateArrival, isNot(AttendanceStatus.present));
      expect(AttendanceStatus.lateArrival, isNot(AttendanceStatus.absent));
      expect(AttendanceStatus.callStatuses, contains(AttendanceStatus.lateArrival));
    });

    test('une déclaration en attente n\'est pas une présence validée', () {
      expect(AttendanceStatus.pendingValidation.isFinal, isFalse);
      expect(AttendanceStatus.present.isFinal, isTrue);
    });
  });

  group('Dates', () {
    test('année scolaire de septembre à août', () {
      expect(Dates.academicYear(DateTime(2026, 11, 15)), '2026-2027');
      expect(Dates.academicYear(DateTime(2027, 3, 1)), '2026-2027');
      expect(Dates.academicYear(DateTime(2027, 9, 1)), '2027-2028');
    });

    test('début de semaine le lundi', () {
      expect(Dates.startOfWeek(DateTime(2026, 11, 15)), DateTime(2026, 11, 9));
      expect(Dates.startOfWeek(DateTime(2026, 11, 16)), DateTime(2026, 11, 16));
    });

    test('heures courtes', () {
      expect(Dates.shortTime('08:30:00'), '08:30');
      expect(Dates.sql(DateTime(2026, 1, 5)), '2026-01-05');
    });
  });

  test('SessionItem lit la vue session_overview', () {
    final session = SessionItem.fromJson({
      'id': 's1',
      'session_date': '2026-11-16',
      'start_time': '08:30:00',
      'end_time': '10:00:00',
      'status': 'scheduled',
      'subject_name': 'Mathématiques',
      'subject_color': '#1F4B99',
      'group_name': 'Groupe A',
      'class_name': 'Terminale',
      'room_name': 'Salle 12',
      'teacher_name': 'Enseignant Démo',
    });
    expect(session.timeRange, '08:30 – 10:00');
    expect(session.groupLabel, 'Terminale · Groupe A');
    expect(session.cancelled, isFalse);
  });

  test('Complaint lit les relations imbriquées', () {
    final complaint = Complaint.fromJson({
      'id': 'c1',
      'attendance_id': 'a1',
      'student_id': 'u1',
      'reason': 'Certificat médical',
      'status': 'escalated',
      'created_at': '2026-11-15T10:00:00Z',
      'students': {
        'student_number': 'E1',
        'profiles': {'full_name': 'Étudiante Démo'},
      },
      'attendance': {
        'session_id': 's1',
        'sessions': {
          'session_date': '2026-11-02',
          'start_time': '08:30:00',
          'subjects': {'name': 'Mathématiques'},
        },
      },
      'complaint_attachments': [
        {'id': 'f1', 'storage_path': 'u1/c1/x.pdf', 'file_name': 'x.pdf'},
      ],
    });
    expect(complaint.status, ComplaintStatus.escalated);
    expect(complaint.status.open, isTrue);
    expect(complaint.studentName, 'Étudiante Démo');
    expect(complaint.sessionLabel, 'Mathématiques · 02/11/2026 · 08:30');
    expect(complaint.attachments.single.fileName, 'x.pdf');
  });

  test('AuditEntry ne garde que les colonnes modifiées', () {
    final entry = AuditEntry.fromJson({
      'id': 'l1',
      'action': 'update',
      'table_name': 'attendance',
      'record_id': 'a1',
      'created_at': '2026-11-15T10:00:00Z',
      'old_data': {'status': 'present', 'comment': null, 'updated_at': '1'},
      'new_data': {'status': 'late', 'comment': null, 'updated_at': '2'},
    });
    expect(entry.changes.keys, ['status']);
    expect(entry.changes['status'], ('present', 'late'));
  });

  group('Navigation par rôle', () {
    test('chaque rôle a son menu', () {
      final student = navItemsFor(UserRole.student).map((i) => i.label);
      final teacher = navItemsFor(UserRole.teacher).map((i) => i.label);
      final director = navItemsFor(UserRole.director).map((i) => i.label);
      expect(student, contains('Présences'));
      expect(teacher, isNot(contains('Présences')));
      expect(director, containsAll(['Administration', 'Supervision', 'Audit']));
      expect(student, isNot(contains('Audit')));
    });

    test('la sous-page sélectionne la bonne entrée', () {
      final items = navItemsFor(UserRole.director);
      final index = RoleShell.selectedIndex(
        items,
        '/directeur',
        '/directeur/administration/classes',
      );
      expect(items[index].label, 'Administration');
      expect(
        items[RoleShell.selectedIndex(items, '/directeur', '/directeur')].label,
        'Accueil',
      );
    });

    test('un enseignant ne peut pas ouvrir la supervision', () {
      const decision = RedirectDecision(
        initializing: false,
        authenticated: true,
        blocked: false,
        location: '/directeur/supervision',
        role: UserRole.teacher,
      );
      expect(resolveRedirect(decision), '/enseignant');
    });
  });
}
