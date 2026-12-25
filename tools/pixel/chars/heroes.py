# 한 줄이 캐릭터 하나. 값의 뜻은 tools/pixel/build.py 위쪽 설명을 본다.
CHARS = {
    "napoleon": dict(src="heroes/napoleon", h=116, kind="human", face=(.52, .10), sat=1.2),
    "cleopatra": dict(src="heroes/cleopatra", h=114, kind="human", face=(.74, .08), lift=.87, sat=1.2),
    "yi_sun_sin": dict(src="heroes/yi_sun_sin", h=118, kind="human", face=(.53, .10), colors=44,
                       erase=[[(.395, .10), (.425, .13), (.425, .15), (.405, .175), (.39, .15)], [(.335, .064), (.39, .044), (.385, .062)]]),
    "joan_of_arc": dict(src="heroes/joan_of_arc", h=118, kind="human", face=(.45, .15), lift=.9, sat=1.25,
                        erase=[[(.49, .06), (.63, .06), (.63, .21), (.515, .223), (.505, .213), (.515, .20), (.522, .18), (.518, .15), (.512, .13), (.50, .115), (.487, .105)]]),
    "genghis_khan": dict(src="heroes/genghis_khan", h=116, kind="human", face=(.47, .08), lift=1.15),
    "musashi": dict(src="heroes/musashi", h=116, kind="human", face=(.46, .08), sat=1.2, sharp=70, colors=44),
}
