extends GutTest

func test_season_and_year_rollover() -> void:
	TimeManager.year = 1
	TimeManager.season_index = 3 # winter
	TimeManager.day = 28
	TimeManager.advance_day(false)
	assert_eq(TimeManager.year, 2)
	assert_eq(TimeManager.get_season(), "spring")
	assert_eq(TimeManager.day, 1)

func test_pass_out_at_0200() -> void:
	TimeManager.year = 1
	TimeManager.season_index = 0
	TimeManager.day = 1
	TimeManager.minute_of_day = 1550
	TimeManager.advance_minutes(10)
	assert_eq(TimeManager.day, 2)
	assert_eq(TimeManager.minute_of_day, TimeManager.START_MINUTE)
