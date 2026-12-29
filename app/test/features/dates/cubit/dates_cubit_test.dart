import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/features/dates/cubit/dates_cubit.dart';

void main() {
  final may = DateTime(2027, 5);

  test('starts on the year of the next holiday', () {
    expect(DatesCubit().state, const DatesState());
  });

  blocTest<DatesCubit, DatesState>(
    'a day opens its month, and back leads to the year it is in',
    build: DatesCubit.new,
    act: (cubit) => cubit
      ..open(DateTime(2027, 5, 19))
      ..back(),
    expect: () => [
      DatesState(year: 2027, month: may),
      const DatesState(year: 2027),
    ],
  );

  blocTest<DatesCubit, DatesState>(
    'home leads from a month to its year, and from there to the first one',
    build: DatesCubit.new,
    seed: () => DatesState(year: 2027, month: may),
    act: (cubit) => cubit
      ..home()
      ..home(),
    expect: () => [const DatesState(year: 2027), const DatesState()],
  );

  blocTest<DatesCubit, DatesState>(
    'shows the year picked',
    build: DatesCubit.new,
    act: (cubit) => cubit.showYear(2026),
    expect: () => [const DatesState(year: 2026)],
  );
}
