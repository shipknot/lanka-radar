import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

final class DatesState extends Equatable {
  const DatesState({this.year, this.month});

  /// The year picked; the next holiday's without one.
  final int? year;

  /// The first day of the month open; null on the year.
  final DateTime? month;

  @override
  List<Object?> get props => [year, month];
}

/// Where Dates is: a year, or one of its months.
class DatesCubit extends Cubit<DatesState> {
  DatesCubit() : super(const DatesState());

  void showYear(int year) => emit(DatesState(year: year));

  /// Opens the month [day] is in.
  void open(DateTime day) =>
      emit(DatesState(year: day.year, month: DateTime(day.year, day.month)));

  /// Back to the year the month is in.
  void back() => emit(DatesState(year: state.year));

  /// Back to the year, and from there to the one shown first.
  void home() => state.month == null ? emit(const DatesState()) : back();
}
