// Recibe las líneas de tiempo de integration_test/perf_test.dart y escribe los resúmenes en
// build/<clave>.timeline_summary.json.
//
//   cd app && flutter drive --profile --no-dds --driver=test_driver/perf_driver.dart \
//     --target=integration_test/perf_test.dart -d <id-del-teléfono>
import 'package:flutter_driver/flutter_driver.dart' as driver;
import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver(
      responseDataCallback: (data) async {
        if (data == null) return;
        for (final key in data.keys) {
          final timeline = driver.Timeline.fromJson(data[key] as Map<String, dynamic>);
          await driver.TimelineSummary.summarize(timeline).writeTimelineToFile(key, pretty: true);
        }
      },
    );
