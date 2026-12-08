import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';

void main() {
  test('WorkshopDashboard.fromJson parses quality grades, safetyCappedJobs, deltas, and topTemplates', () {
    final dash = WorkshopDashboard.fromJson(<String, dynamic>{
      'days': 14,
      'generatedAt': '2026-12-02T10:00:00Z',
      'today': <String, dynamic>{'date': '2026-12-02', 'created': 3, 'published': 2},
      'previousCreated': 10,
      'previousPublished': 8,
      'trend': <Map<String, dynamic>>[
        <String, dynamic>{'date': '2026-12-01', 'created': 4, 'published': 3},
        <String, dynamic>{'date': '2026-12-02', 'created': 3, 'published': 2},
      ],
      'turnaround': <String, dynamic>{'averageMinutes': 135, 'sampleSize': 5},
      'quality': <String, dynamic>{
        'averageScore': 86,
        'scoredJobs': 5,
        'safetyCappedJobs': 1,
        'grades': <Map<String, dynamic>>[
          <String, dynamic>{'grade': 'A', 'count': 3},
          <String, dynamic>{'grade': 'B', 'count': 2},
        ],
      },
      'staff': <String, dynamic>{'technicians': 3, 'withOpenJobs': 2, 'top': <dynamic>[]},
      'customers': <String, dynamic>{'served': 5, 'repeat': 1, 'top': <dynamic>[]},
      'reports': <String, dynamic>{
        'versions': 5,
        'published': 5,
        'documents': 5,
        'readyDocuments': 5,
        'failedDocuments': 0,
        'exportBytes': 102400,
        'activeLinks': 4,
        'revokedLinks': 0,
      },
      'topTemplates': <Map<String, dynamic>>[
        <String, dynamic>{
          'templateId': 'tpl-1',
          'name': 'Full Pre-Purchase',
          'jobs': 9,
          'published': 7,
        },
      ],
      'activity': <dynamic>[],
    });

    expect(dash.previousCreated, 10);
    expect(dash.previousPublished, 8);
    expect(dash.quality.safetyCappedJobs, 1);
    expect(dash.quality.grades.length, 2);
    expect(dash.topTemplates.single.name, 'Full Pre-Purchase');
    expect(dash.topTemplates.single.published, 7);
  });

  test('ws_format helpers format bytes, turnaround, percentages, and relative time', () {
    expect(wsBytes(512), wsLtr('512 B'));
    expect(wsBytes(102400), wsLtr('100 KB'));
    expect(wsBytes(25794969), wsLtr('24.6 MB'));
    expect(wsTurnaroundDuration(95), wsLtr('1h 35m'));
    expect(wsTurnaroundDuration(0), '');
    expect(wsPercentage(84), wsLtr('84%'));
    expect(
      wsJobTitle(make: 'Toyota', model: 'Yaris', customer: 'Ali'),
      'Toyota Yaris',
    );
    expect(wsJobTitle(make: '', model: '', customer: 'Ali'), 'Ali');
    final now = DateTime.utc(2026, 12, 8, 12, 0);
    expect(
      wsRelativeTime(
        now.subtract(const Duration(minutes: 15)),
        minutes: '{count} min ago',
        hours: '{count} h ago',
        days: '{count} d ago',
        now: now,
      ),
      '15 min ago',
    );
  });
}
