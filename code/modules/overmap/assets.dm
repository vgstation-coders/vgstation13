/**
 * Star map sprites for the shuttle console's TGUI, as CSS classes "overmap32x32 <state>" and "overmap480x480 chart_bg".
 *
 * icons/ui/overmap/overmap.dmi: stations, sites, encounters, planets (the planet scanner's art at half size)
 * and ships drawn nose north, with "_n", "_ne", "_e"... states for each heading.
 * icons/ui/overmap/chart.dmi: the chart's starfield background.
 */
/datum/asset/spritesheet/overmap
	name = "overmap"

/datum/asset/spritesheet/overmap/register()
	InsertAll("", 'icons/ui/overmap/overmap.dmi')
	Insert("chart_bg", 'icons/ui/overmap/chart.dmi', "chart_bg")
	return ..()
