--!nonstrict
--[[ Каталог звуков (сгенерирован один раз, правится руками). Sounds.list[имя] = {ids={варианты}, vol, pitch={от,до}, dist, cd, max, bus, loop, pr}.
Вариант — id или {id, from=, len=, k=поправка громкости}. Играет client/Controllers/Audio. Источники: открытые звуки ProSoundEffects, APM и самого Roblox. ]]
local S = {}
local Sounds = { list = S }

-- интерфейс
S.hover = { ids = { 10066931761 }, vol = 1.95, pitch = { .98, 1.02 }, cd = .07, max = 2, bus = "ui", pr = 70 }
S.click = { ids = { { 15675059323, k = .36 }, { 15675032796, k = 1.64 } }, vol = 1.5, pitch = { .98, 1.02 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.open = { ids = { { 15675024286, k = .8 }, { 15675028888, k = 1.2 } }, vol = .38, pitch = { .98, 1.02 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.close = { ids = { 10066914500 }, vol = 3, pitch = { .98, 1.02 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.tab = { ids = { { 10128760939, len = .16 }, 10066968815 }, vol = 3, pitch = { .98, 1.02 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.error = { ids = { { 9113085321, from = .38, len = .35 } }, vol = .31, pitch = { 1.2, 1.25 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.coin = { ids = { { 9113848518, k = 1.77 }, 9113848728, { 127645268874265, len = .42, k = .38 } }, vol = 1.7, pitch = { .98, 1.02 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.buy = { ids = { 10066947742 }, vol = 1.45, pitch = { .98, 1.02 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.sell = { ids = { { 9113849306, len = 2.47 }, 9125726243 }, vol = 1.05, pitch = { .98, 1.02 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.item_take = { ids = { { 9113562414, k = .59 }, 9113564136, 9113564579 }, vol = 3, pitch = { .98, 1.02 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.item_drop = { ids = { { 9116171586, k = 1.27 }, { 9113248672, k = .76 }, { 9113248780, len = .28 } }, vol = 2.21, pitch = { .98, 1.02 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.equip_metal = { ids = { { 9113156159, len = .34 }, { 9113156353, from = .26 }, { 9113156355, from = .89, len = .9, k = .35 } }, vol = 1.06, pitch = { .98, 1.02 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.equip_leather = { ids = { 9116253899, { 9116250707, len = 1.08 }, { 9116194425, len = .34 } }, vol = 3, pitch = { .98, 1.02 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.equip_cloth = { ids = { { 9113823418, from = .24, len = .42, k = .78 }, 9113823745, { 9113824230, from = .17 } }, vol = 3, pitch = { .98, 1.02 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.equip_wood = { ids = { { 9120799109, k = 1.35 }, { 9120799495, k = .65 } }, vol = 1.91, pitch = { .98, 1.02 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.equip_jewel = { ids = { { 9113763528, from = .19, k = .7 }, { 9113763589, from = .83 }, { 9113763590, k = 1.62 } }, vol = .3, pitch = { .98, 1.02 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.gem_in = { ids = { { 9126072697, from = .9, len = 1.09, k = .77 }, { 9114596148, from = .18, k = 1.23 } }, vol = .68, pitch = { .98, 1.02 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.up_ok = { ids = { { 9113133841, len = .3 }, { 9113134019, len = .29 }, { 9113134222, len = .3, k = .77 } }, vol = .43, pitch = { .98, 1.02 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.up_fail = { ids = { { 9113129897, len = .53 }, { 9113130029, len = .39 }, { 9113130566, len = .44 } }, vol = .7, pitch = { .7, .75 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.up_break = { ids = { { 9114591322, len = .42, k = 1.59 }, { 9114591515, from = 1.04, len = .75, k = .41 } }, vol = .35, pitch = { .85, .95 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.craft = { ids = { { 9113445297, len = .45 }, { 9113445305, len = .48, k = .55 }, { 9113445306, len = .47 }, { 9113445451, len = .36, k = 1.31 } }, vol = .6, pitch = { .98, 1.02 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.node = { ids = { 9126073303, 9126073953 }, vol = 2.21, pitch = { 1, 1.04 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.keynode = { ids = { 9116394545, { 9116394756, len = 3 } }, vol = 3, pitch = { .98, 1.02 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.level = { ids = { { 1845287239, from = .23, len = 3.63 } }, vol = .66, cd = .04, max = 3, bus = "ui", pr = 70 }
S.quest_new = { ids = { { 9117231359, from = .53, k = .47 }, 9117231479, { 9117231544, k = 1.8 } }, vol = .39, pitch = { .98, 1.02 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.quest_step = { ids = { { 9119802009, len = .74 }, { 9119802022, len = .74 } }, vol = 2.02, pitch = { .98, 1.02 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.quest_done = { ids = { { 1845415163, from = .22, len = 3.92 } }, vol = .27, cd = .04, max = 3, bus = "ui", pr = 70 }
S.achieve = { ids = { { 1839894584, len = 3.56 } }, vol = .19, cd = .04, max = 3, bus = "ui", pr = 70 }
S.invite = { ids = { { 9114134470, len = 2.87 }, { 17208361335, len = .62 } }, vol = .32, cd = .04, max = 3, bus = "ui", pr = 70 }
S.guild = { ids = { { 9114630820, from = .23, len = 6 } }, vol = .26, pitch = { .98, 1.02 }, cd = .04, max = 3, bus = "ui", pr = 70 }
S.trade_done = { ids = { { 9113728042, k = .56 }, { 9113728049, len = 1.3, k = 1.44 } }, vol = .65, pitch = { .98, 1.02 }, cd = .04, max = 3, bus = "ui", pr = 70 }
-- добыча
S.drop_1 = { ids = { { 9116171586, k = .74 }, { 9116172359, k = 1.26 } }, vol = 1.29, pitch = { .95, 1.05 }, dist = 60, cd = .08, max = 4, pr = 65 }
S.drop_2 = { ids = { { 9113848518, k = 1.38 }, { 9113848728, k = .62 } }, vol = 1.74, pitch = { .8, .85 }, dist = 60, cd = .08, max = 4, pr = 65 }
S.drop_3 = { ids = { { 9119802009, len = .74 }, { 9119802022, len = .74 } }, vol = 2.54, pitch = { 1.2, 1.24 }, dist = 60, cd = .08, max = 4, pr = 65 }
S.drop_4 = { ids = { { 9126072697, from = .9, len = 1.09 }, { 9126072698, from = .29, len = 1.09 }, { 9126072983, from = .09, k = 1.82 } }, vol = .66, pitch = { .97, 1.03 }, dist = 60, cd = .08, max = 4, pr = 65 }
S.drop_5 = { ids = { { 9125634964, len = 3.6, k = .81 }, { 9125635005, len = 4.4, k = 1.19 } }, vol = .67, pitch = { .97, 1.03 }, dist = 60, cd = .08, max = 4, pr = 65 }
S.drop_6 = { ids = { { 1845391871, from = .22, len = 4.47 } }, vol = 1.23, dist = 60, cd = .08, max = 4, pr = 65 }
S.pick = { ids = { 9113562414, { 9113564136, k = 1.34 }, 9113248672 }, vol = 2.24, pitch = { .97, 1.03 }, dist = 60, cd = .08, max = 4, pr = 65 }
S.gold = { ids = { { 9125444505, len = .56, k = .66 }, { 9125444528, len = .63, k = .55 }, { 9113848943, len = .39, k = 1.93 }, { 9113849011, len = .4, k = 1.34 } }, vol = .57, pitch = { .97, 1.03 }, dist = 60, cd = .08, max = 4, pr = 65 }
S.orb = { ids = { { 9116405618, len = .67, k = .59 }, { 9126076030, k = 1.41 } }, vol = 2.13, pitch = { .97, 1.03 }, dist = 60, cd = .08, max = 4, pr = 65 }
-- взмахи и выстрелы
S.swing_sword = { ids = { { 12222216, from = .35 }, { 9119749044, k = .77 }, { 9119749145, len = .37 }, { 9119749262, from = .43, len = 1.4, k = 3.16 } }, vol = .46, pitch = { .92, 1.1 }, dist = 60, cd = .05, max = 4, pr = 30 }
S.swing_axe = { ids = { { 9120728815, len = .31, k = .8 }, { 9120728883, len = .28 }, { 9120729005, from = .13, len = .24 } }, vol = 2.69, pitch = { .85, .95 }, dist = 60, cd = .05, max = 4, pr = 30 }
S.swing_mace = { ids = { { 9120629501, k = .37 }, { 9120629930, from = .15, len = 1.4, k = 1.39 }, { 9120728815, len = .31 } }, vol = 2.16, pitch = { .75, .85 }, dist = 60, cd = .05, max = 4, pr = 30 }
S.swing_dagger = { ids = { { 9116197517, k = 1.2 }, { 9120716440, from = .09, len = 1.17, k = .2 }, { 9116197246, len = .26, k = 1.38 }, { 9116197251, from = .13, len = .39, k = .8 } }, vol = 1.21, pitch = { 1.15, 1.3 }, dist = 60, cd = .05, max = 4, pr = 30 }
S.swing_wand = { ids = { 9125647528, 9125647857, 9125647866 }, vol = .35, pitch = { 1.1, 1.25 }, dist = 60, cd = .05, max = 4, pr = 30 }
S.swing_greatsword = { ids = { { 9119749044, k = .72 }, { 9119749145, len = .37 }, { 9119749262, from = .43, len = 1.4, k = 2.99 } }, vol = .48, pitch = { .7, .8 }, dist = 60, cd = .05, max = 4, pr = 30 }
S.swing_greataxe = { ids = { { 9120728815, len = .31, k = .8 }, { 9120728883, len = .28 }, { 9120729005, from = .13, len = .24 } }, vol = 2.69, pitch = { .65, .75 }, dist = 60, cd = .05, max = 4, pr = 30 }
S.swing_hammer = { ids = { { 9120629501, k = .42 }, { 9120629930, from = .15, len = 1.4, k = 1.58 } }, vol = 1.9, pitch = { .6, .7 }, dist = 60, cd = .05, max = 4, pr = 30 }
S.swing_spear = { ids = { { 9113610389, k = 1.36 }, 9113610400, { 9113611190, k = .78 } }, vol = 2.04, pitch = { .75, .85 }, dist = 60, cd = .05, max = 4, pr = 30 }
S.swing_scythe = { ids = { { 9113612424, k = 4 }, { 9126229255, len = .52 }, { 9126229273, len = .44 } }, vol = .3, pitch = { .8, .9 }, dist = 60, cd = .05, max = 4, pr = 30 }
S.swing_staff = { ids = { { 9113610389, k = 1.36 }, 9113610400, { 9113611190, k = .78 } }, vol = 2.04, pitch = { .55, .65 }, dist = 60, cd = .05, max = 4, pr = 30 }
S.swing_bow = { ids = { { 9114000843, len = .2 }, 9114000974, { 9114001125, len = .25 } }, vol = 1.26, pitch = { 1.05, 1.2 }, dist = 60, cd = .05, max = 4, pr = 30 }
-- попадания и герой
S.hit_flesh = { ids = { { 9113518607, len = .15, k = .71 }, { 9113518750, len = .15, k = .58 }, { 9114486900, from = .18, len = .36, k = 1.29 }, { 9114486901, k = 1.63 } }, vol = 1.84, pitch = { .9, 1.12 }, dist = 70, cd = .04, max = 5, pr = 30 }
S.hit_bone = { ids = { { 9113538757, len = .56, k = .62 }, { 9113538913, from = .69, len = 1.4 }, { 9119558965, len = 1.4, k = 1.85 } }, vol = 1.62, pitch = { .9, 1.12 }, dist = 70, cd = .04, max = 5, pr = 30 }
S.hit_stone = { ids = { { 9118622424, k = 1.83 }, { 9118623491, k = 1.19 }, { 9118627392, len = .28, k = .6 }, { 9118596772, len = .36, k = .81 } }, vol = 1.64, pitch = { .9, 1.12 }, dist = 70, cd = .04, max = 5, pr = 30 }
S.hit_metal = { ids = { { 9119746592, len = .35 }, { 9119746598, len = .26, k = 1.32 }, { 9119746751, len = .58, k = .7 } }, vol = .34, pitch = { .9, 1.12 }, dist = 70, cd = .04, max = 5, pr = 30 }
S.hit_slime = { ids = { 9120590649, 9120590829, 9120590838 }, vol = 3, pitch = { .9, 1.12 }, dist = 70, cd = .04, max = 5, pr = 30 }
S.hit_ice = { ids = { { 9114856903, from = .36, len = .24 }, { 9114856917, from = .63, len = 1.27, k = .62 }, { 9114856932, from = .41, len = .16, k = 1.78 } }, vol = 1.43, pitch = { .9, 1.12 }, dist = 70, cd = .04, max = 5, pr = 30 }
S.hit_ghost = { ids = { { 9114572768, len = 1.4, k = 1.67 }, { 9125639986, len = .42, k = .81 }, 9125639997 }, vol = 1.8, pitch = { 1, 1.2 }, dist = 70, cd = .04, max = 5, pr = 30 }
S.hit_wood = { ids = { { 9120885223, len = .37 }, { 9120885460, len = .38, k = 1.16 }, { 9120885468, len = .49, k = .8 } }, vol = 1.72, pitch = { .9, 1.12 }, dist = 70, cd = .04, max = 5, pr = 30 }
S.crit = { ids = { { 9119747120, len = .2 }, { 9119747138, len = .26 }, { 9113225186, len = .55, k = .39 } }, vol = .82, pitch = { .9, 1.12 }, dist = 70, cd = .04, max = 5, pr = 30 }
S.block = { ids = { 9119072631, 9119072890, { 9119072899, k = .76 } }, vol = 1.27, pitch = { .9, 1.12 }, dist = 70, cd = .04, max = 5, pr = 30 }
S.evade = { ids = { { 9120716440, from = .09, len = 1.17, k = .29 }, { 9125714629, from = .12, len = .91, k = 1.43 }, { 9125714630, from = .11, len = .55 } }, vol = 1.3, pitch = { .9, 1.12 }, dist = 70, cd = .04, max = 5, pr = 30 }
S.barrier_break = { ids = { { 9114590265, len = 2 }, { 9114590269, from = .27 }, { 9114590297, from = .76, len = 1.22 } }, vol = 1.12, pitch = { 1.05, 1.15 }, dist = 70, cd = .04, max = 5, pr = 30 }
S.hero_hurt = { ids = { { 9116395089, len = 1.4 }, { 9116451377, from = 1.27, len = .33, k = .31 }, 9116451392 }, vol = 2.75, pitch = { .9, 1.12 }, dist = 70, cd = .04, max = 5, pr = 30 }
S.hero_die = { ids = { { 9113470178, len = .43 }, { 9113478240, from = .47, len = .37, k = 1.45 }, { 9113478374, from = .21, len = 1.35 } }, vol = .68, pitch = { .9, 1.12 }, dist = 70, cd = .04, max = 5, pr = 30 }
S.dodge = { ids = { { 9113818106, len = 1.4 }, 9113818130, 9113818340 }, vol = 3, pitch = { 1, 1.15 }, dist = 70, cd = .04, max = 5, pr = 30 }
S.drink = { ids = { 9114171849, 9114171855, { 9114171955, from = .24 } }, vol = 3, pitch = { .9, 1.12 }, dist = 70, cd = .04, max = 5, pr = 30 }
-- умения: fire cold light void holy poison earth wind shadow blood
S.cast_fire = { ids = { { 9114439868, from = .24, k = 1.93 }, { 9114439997, from = .41, len = .55 }, { 9114441443, from = .35, len = .29 } }, vol = .67, pitch = { .94, 1.07 }, dist = 90, cd = .08, max = 4, pr = 35 }
S.fly_fire = { ids = { 9114429501 }, vol = .13, dist = 70, cd = .05, max = 3, loop = true, pr = 20 }
S.boom_fire = { ids = { 9117982449, 9117982450, { 9119236749, len = 1.37, k = 2.82 } }, vol = .77, pitch = { .92, 1.08 }, dist = 130, cd = .08, max = 4, pr = 45 }
S.zone_fire = { ids = { { 9112780193, len = 4 }, { 9112780212, len = 4 } }, vol = 3, dist = 70, cd = .2, max = 3, pr = 20 }
S.cast_cold = { ids = { { 9125611291, from = .28, len = 2.5, k = .2 }, { 9126071469, from = .17 }, { 9126071757, from = .14 } }, vol = 2.43, pitch = { .94, 1.07 }, dist = 90, cd = .08, max = 4, pr = 35 }
S.fly_cold = { ids = { { 9113324270, k = 1.71 }, { 9113324334, k = .29 } }, vol = 1.75, pitch = { 1.5, 1.6 }, dist = 70, cd = .05, max = 3, loop = true, pr = 20 }
S.boom_cold = { ids = { { 9125610305, from = .42, len = 1.96 }, { 9125610574, from = .48, len = 1.25 }, { 9114591322, len = .42, k = 2.6 } }, vol = .53, pitch = { .92, 1.08 }, dist = 130, cd = .08, max = 4, pr = 45 }
S.zone_cold = { ids = { 9113203785 }, vol = .46, pitch = { 1.2, 1.3 }, dist = 70, cd = .2, max = 3, loop = true, pr = 20 }
S.cast_light = { ids = { { 9113147382, len = .63, k = 3.55 }, { 9113147418, len = 1.06, k = .51 }, 9113147430 }, vol = .62, pitch = { .94, 1.07 }, dist = 90, cd = .08, max = 4, pr = 35 }
S.fly_light = { ids = { { 9114246318, k = .72 }, 9114246752, { 9114235895, k = 3.43 } }, vol = .54, dist = 70, cd = .05, max = 3, loop = true, pr = 20 }
S.boom_light = { ids = { { 9126066473, from = .41, len = 3.34 }, { 9126066822, from = .7, len = 1.86 }, { 9126067187, from = .29, len = 2.68 } }, vol = 1.23, pitch = { .92, 1.08 }, dist = 130, cd = .08, max = 4, pr = 45 }
S.zone_light = { ids = { { 9114235895, k = 1.48 }, { 9114235945, k = .52 } }, vol = 1.42, dist = 70, cd = .2, max = 3, loop = true, pr = 20 }
S.cast_void = { ids = { { 9126077155, from = 1.16, len = 1.27 }, { 9126077175, from = .47, len = 1.48 }, { 9126078127, from = .37, k = 1.46 } }, vol = .72, pitch = { .94, 1.07 }, dist = 90, cd = .08, max = 4, pr = 35 }
S.fly_void = { ids = { 9120748924, 9120749311 }, vol = .39, pitch = { .7, .8 }, dist = 70, cd = .05, max = 3, loop = true, pr = 20 }
S.boom_void = { ids = { { 9119790975, from = 1.07, len = 2.45 }, { 9119791164, from = .5, len = 2.13, k = .74 }, { 9119378289, len = 1.49 } }, vol = 1.53, pitch = { .92, 1.08 }, dist = 130, cd = .08, max = 4, pr = 45 }
S.zone_void = { ids = { 9114353261, 9114353372 }, vol = 1.46, dist = 70, cd = .2, max = 3, loop = true, pr = 20 }
S.cast_holy = { ids = { { 9125634964, len = 2.5, k = .26 }, { 9116393424, len = 1.32 }, { 9116393512, len = 1.08, k = 1.23 } }, vol = 1.15, pitch = { .94, 1.07 }, dist = 90, cd = .08, max = 4, pr = 35 }
S.fly_holy = { ids = { { 9125646472, from = .86, len = 2.18 }, { 9125646705, from = .45 } }, vol = .61, pitch = { 1.2, 1.3 }, dist = 70, cd = .05, max = 3, pr = 20 }
S.boom_holy = { ids = { { 9116384473, from = .22, len = .95, k = .68 }, { 9116384483, from = .22, len = 1.24 }, { 9114302200, from = .13, len = 1.37, k = 1.53 } }, vol = .84, pitch = { .92, 1.08 }, dist = 130, cd = .08, max = 4, pr = 45 }
S.zone_holy = { ids = { 9125602726, 9125604582 }, vol = .38, pitch = { 1.3, 1.4 }, dist = 70, cd = .2, max = 3, loop = true, pr = 20 }
S.cast_poison = { ids = { { 9113606788, from = .12, len = 1.66 }, { 9113606809, from = .21, k = 2.17 }, { 9113606810, from = .13 } }, vol = 1.38, pitch = { .94, 1.07 }, dist = 90, cd = .08, max = 4, pr = 35 }
S.fly_poison = { ids = { 9112871887 }, vol = 1.91, dist = 70, cd = .05, max = 3, loop = true, pr = 20 }
S.boom_poison = { ids = { { 9119991422, from = 1.38 }, { 9119991425, from = .46, len = 1.66 }, { 9119991431, from = .39, len = 1.66 } }, vol = .57, pitch = { .92, 1.08 }, dist = 130, cd = .08, max = 4, pr = 45 }
S.zone_poison = { ids = { { 9120304939, k = .45 }, { 9120305753, k = 1.55 } }, vol = .4, dist = 70, cd = .2, max = 3, loop = true, pr = 20 }
S.cast_earth = { ids = { { 9118617328, k = .84 }, 9118617342, { 9118616114, len = .18, k = 4 } }, vol = .25, pitch = { .8, .9 }, dist = 90, cd = .08, max = 4, pr = 35 }
S.fly_earth = { ids = { 9125878391, 9125878625 }, vol = .44, dist = 70, cd = .05, max = 3, loop = true, pr = 20 }
S.boom_earth = { ids = { { 9118582917, from = .55, len = .53 }, { 9118582938, from = .18, len = .57, k = .78 }, { 9118582978, from = .12 } }, vol = 3, pitch = { .92, 1.08 }, dist = 130, cd = .08, max = 4, pr = 45 }
S.zone_earth = { ids = { 9112795295, 9112795399 }, vol = 1.08, dist = 70, cd = .2, max = 3, loop = true, pr = 20 }
S.cast_wind = { ids = { { 9116415881, from = .74, len = 2.09, k = .2 }, { 9117173469, from = 1.75, len = .2 }, { 9117173689, len = .15 } }, vol = 2.99, pitch = { .94, 1.07 }, dist = 90, cd = .08, max = 4, pr = 35 }
S.fly_wind = { ids = { { 9113324270, k = 1.75 }, { 9113324496, k = .25 } }, vol = 1.71, dist = 70, cd = .05, max = 3, loop = true, pr = 20 }
S.boom_wind = { ids = { { 9116410164, from = .68, len = 1.51, k = .78 }, { 9116410978, from = .37, len = 1.44 }, { 9116411491, from = .65, k = 1.58 } }, vol = .74, pitch = { .92, 1.08 }, dist = 130, cd = .08, max = 4, pr = 45 }
S.zone_wind = { ids = { { 9113732046, k = .63 }, { 9113732197, k = 1.37 } }, vol = .91, dist = 70, cd = .2, max = 3, loop = true, pr = 20 }
S.cast_shadow = { ids = { { 9118158081, len = .84, k = 2.48 }, { 9118158113, len = .75, k = .79 }, { 9118158252, len = .83 } }, vol = 1.12, pitch = { .94, 1.07 }, dist = 90, cd = .08, max = 4, pr = 35 }
S.fly_shadow = { ids = { 9125440130 }, vol = 3, dist = 70, cd = .05, max = 3, loop = true, pr = 20 }
S.boom_shadow = { ids = { { 9120984699, from = .18, len = .69 }, { 9120984892, len = .34 }, { 9118159031, from = .31, k = .44 } }, vol = 2.79, pitch = { .7, .8 }, dist = 130, cd = .08, max = 4, pr = 45 }
S.zone_shadow = { ids = { 9114228774, 9114228832 }, vol = 1, pitch = { .8, .9 }, dist = 70, cd = .2, max = 3, loop = true, pr = 20 }
S.cast_blood = { ids = { { 9113464462, k = .81 }, { 9113464550, len = .43 }, { 9113783490, from = .12, len = 2.5, k = 2.11 } }, vol = 1.12, pitch = { .94, 1.07 }, dist = 90, cd = .08, max = 4, pr = 35 }
S.fly_blood = { ids = { 9120573431, 9120573438 }, vol = 3, dist = 70, cd = .05, max = 3, loop = true, pr = 20 }
S.boom_blood = { ids = { { 9113663393, len = .64, k = 1.85 }, 9113663566, 9113464462 }, vol = 1.62, pitch = { .75, .85 }, dist = 130, cd = .08, max = 4, pr = 45 }
S.zone_blood = { ids = { 9114031425, 9114031506 }, vol = .88, dist = 70, cd = .2, max = 3, loop = true, pr = 20 }
-- монстры по семействам
S.mob_beast_alert = { ids = { 9120790555, { 9120790837, k = 1.78 }, { 9120790847, from = .13 } }, vol = .67, pitch = { .9, 1.1 }, dist = 80, cd = .8, max = 2, pr = 25 }
S.mob_beast_attack = { ids = { { 9120788137, k = .79 }, { 9120788662, len = 3, k = 1.27 }, { 9120791804, len = 1.02 } }, vol = .66, pitch = { .9, 1.1 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_beast_hurt = { ids = { { 9113951479, from = .11, len = 1.97 }, { 9113951565, from = .39, len = .27 } }, vol = 1.07, pitch = { .9, 1.1 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_beast_die = { ids = { { 9113951479, from = .11, len = 1.97 }, { 9113951565, from = .39, len = .27 } }, vol = 1.07, pitch = { .7, .8 }, dist = 80, cd = .1, max = 3, pr = 25 }
S.mob_vermin_alert = { ids = { 9125478014, { 9113990478, from = .12 } }, vol = .77, pitch = { .9, 1.1 }, dist = 80, cd = .8, max = 2, pr = 25 }
S.mob_vermin_attack = { ids = { { 9113990478, from = .12 }, 9113990809, { 9113990940, k = 2.26 } }, vol = .87, pitch = { .9, 1.1 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_vermin_hurt = { ids = { 9113989919, 9113990017, { 9113990020, len = 2.35, k = .68 } }, vol = .85, pitch = { .9, 1.1 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_vermin_die = { ids = { { 9113983544, from = .15, k = .64 }, { 9113983657, from = .37 }, { 9113983665, from = .35, len = 1.66, k = 1.17 } }, vol = .38, pitch = { .9, 1.1 }, dist = 80, cd = .1, max = 3, pr = 25 }
S.mob_undead_alert = { ids = { 9113636490, 9113636491, 9113636681 }, vol = 1.7, pitch = { .7, .85 }, dist = 80, cd = .8, max = 2, pr = 25 }
S.mob_undead_attack = { ids = { 9125477256 }, vol = 1.08, pitch = { .7, .85 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_undead_hurt = { ids = { { 9114029789, len = .72, k = .6 }, { 9114029889, len = .48 }, { 9114029937, len = .3, k = 2.88 } }, vol = .75, pitch = { .7, .85 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_undead_die = { ids = { 9114572942, 9114572768 }, vol = 3, pitch = { .65, .75 }, dist = 80, cd = .1, max = 3, pr = 25 }
S.mob_construct_alert = { ids = { { 9125869107, len = .87 }, { 9125869108, len = .83 }, { 9125869138, len = .84, k = 1.22 } }, vol = 2.45, pitch = { .75, .9 }, dist = 80, cd = .8, max = 2, pr = 25 }
S.mob_construct_attack = { ids = { { 9118634157, from = .24, len = .63, k = .5 }, { 9118634165, len = .75 }, { 9118634168, from = .15, len = 1.26 } }, vol = 3, pitch = { .75, .9 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_construct_hurt = { ids = { { 9118622424, k = 1.6 }, 9118623491, { 9118627392, len = .28, k = .5 } }, vol = 1.74, pitch = { .75, .9 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_construct_die = { ids = { { 9117371566, from = .23 }, { 9117371791, from = .31, len = 1.58 }, { 9118586292, len = 3, k = .58 } }, vol = .83, pitch = { .75, .9 }, dist = 80, cd = .1, max = 3, pr = 25 }
S.mob_crystal_alert = { ids = { { 9119833793, len = .44 }, { 9119833899, from = .1, len = .43, k = 1.4 }, { 9119834248, k = .72 } }, vol = 1.36, pitch = { .9, 1.1 }, dist = 80, cd = .8, max = 2, pr = 25 }
S.mob_crystal_attack = { ids = { { 9114864953, len = .3, k = 1.33 }, { 9114864971, len = .65 }, { 9114864974, len = .28 } }, vol = .87, pitch = { .9, 1.1 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_crystal_hurt = { ids = { { 9114596148, from = .18, k = 1.68 }, { 9114858583, len = 1.84, k = .32 } }, vol = .7, pitch = { .9, 1.1 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_crystal_die = { ids = { 9114614607, 9114614800, { 9114614806, from = .63, len = 2.36 } }, vol = 3, pitch = { .9, 1.1 }, dist = 80, cd = .1, max = 3, pr = 25 }
S.mob_cult_alert = { ids = { { 9114228469, from = .3, len = 3.5, k = .76 }, { 9114228524, len = 1.85, k = 1.24 } }, vol = .92, pitch = { .85, .95 }, dist = 80, cd = .8, max = 2, pr = 25 }
S.mob_cult_attack = { ids = { { 9126213741, from = .17, len = 3 }, { 9126213765, from = .26, len = 3 }, { 9126213984, from = .16, len = 1.66, k = 1.3 } }, vol = .51, pitch = { .85, .95 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_cult_hurt = { ids = { { 9116454870, from = .11, len = 1.56, k = 1.18 }, { 9116454942, from = .58, len = .63, k = .82 } }, vol = .97, pitch = { .85, .95 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_cult_die = { ids = { { 9114029789, len = .72, k = .6 }, { 9114029889, len = .48 }, { 9114029937, len = .3, k = 2.88 } }, vol = .75, pitch = { .85, .95 }, dist = 80, cd = .1, max = 3, pr = 25 }
S.mob_demon_alert = { ids = { 9113985596, 9113985598, { 9114037509, from = .69, len = 3.5, k = .47 } }, vol = .68, pitch = { .9, 1.1 }, dist = 80, cd = .8, max = 2, pr = 25 }
S.mob_demon_attack = { ids = { { 9113985445, from = .25, k = .35 }, 9125467833, { 9125467848, k = 1.31 } }, vol = 2.29, pitch = { .9, 1.1 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_demon_hurt = { ids = { 9113971433, 9113971531, { 9113971584, k = .79 } }, vol = 2.66, pitch = { .9, 1.1 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_demon_die = { ids = { { 9125478014, k = 1.35 }, { 9114037509, from = .69, len = 3, k = .65 } }, vol = .49, pitch = { .8, .9 }, dist = 80, cd = .1, max = 3, pr = 25 }
S.mob_goblin_alert = { ids = { { 9114624343, from = .12 }, 9114624345, { 9114624494, from = .12 } }, vol = .62, pitch = { .9, 1.1 }, dist = 80, cd = .8, max = 2, pr = 25 }
S.mob_goblin_attack = { ids = { { 9114625189, k = 1.2 }, 9114625192, 9114625205 }, vol = .87, pitch = { .9, 1.1 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_goblin_hurt = { ids = { 9114623727, { 9114623923, from = .14, len = 1.09 } }, vol = .75, pitch = { .9, 1.1 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_goblin_die = { ids = { { 9113634710, k = 1.28 }, 9113634761, 9113634765 }, vol = 2.34, pitch = { 1.15, 1.3 }, dist = 80, cd = .1, max = 3, pr = 25 }
S.mob_human_alert = { ids = { { 9116451377, from = 1.27, len = .33, k = .47 }, { 9116451392, k = 1.53 } }, vol = 1.6, pitch = { .9, 1.1 }, dist = 80, cd = .8, max = 2, pr = 25 }
S.mob_human_attack = { ids = { { 9116451377, from = 1.27, len = .33, k = .6 }, { 9116451392, k = 1.95 }, { 9116451720, from = .17, len = .15 } }, vol = 1.26, pitch = { .9, 1.1 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_human_hurt = { ids = { { 9116454870, from = .11, len = 1.56 }, { 9116454942, from = .58, len = .63, k = .69 }, { 9116455473, from = .56, len = .42, k = 2.34 } }, vol = 1.15, pitch = { .9, 1.1 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_human_die = { ids = { { 9125650883, len = .39 }, { 9125651070, k = 1.32 }, { 9125651079, len = .46, k = .82 } }, vol = .27, pitch = { .9, 1.1 }, dist = 80, cd = .1, max = 3, pr = 25 }
S.mob_object_alert = { ids = { 9120806410 }, vol = 3, pitch = { .9, 1.1 }, dist = 80, cd = .8, max = 2, pr = 25 }
S.mob_object_attack = { ids = { { 9120897289, len = .31 }, { 9120897407, len = .24 } }, vol = .57, pitch = { .9, 1.1 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_object_hurt = { ids = { { 9120897289, len = .31, k = 1.23 }, { 9120897407, len = .24, k = 1.62 }, { 9120888471, len = .17, k = .77 }, { 9120888730, len = .23, k = .71 } }, vol = .4, pitch = { .9, 1.1 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_object_die = { ids = { { 9120873989, from = .33, len = .89, k = .84 }, { 9120873997, from = .4, len = .89, k = 1.32 }, { 9126238681, from = .53, len = 3 } }, vol = .45, pitch = { .9, 1.1 }, dist = 80, cd = .1, max = 3, pr = 25 }
S.mob_plant_alert = { ids = { { 9120880885, from = 1.03, len = .94 }, { 9120881074, from = .54, len = .37, k = 1.34 }, { 9120881086, k = .57 } }, vol = 2.24, pitch = { .75, .9 }, dist = 80, cd = .8, max = 2, pr = 25 }
S.mob_plant_attack = { ids = { 9113615753, 9113615855, 9113616170 }, vol = 3, pitch = { .75, .9 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_plant_hurt = { ids = { { 9119231607, from = .09, len = .28 }, { 9119231857, from = .46, len = .29 }, { 9119231871, from = .72, len = .71, k = 1.67 } }, vol = 1.8, pitch = { .75, .9 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_plant_die = { ids = { { 9120258724, k = 1.74 }, { 9120258936, from = .78 }, { 9120258937, len = .59, k = .72 } }, vol = .59, pitch = { .75, .9 }, dist = 80, cd = .1, max = 3, pr = 25 }
S.mob_slime_alert = { ids = { { 9119990100, from = .6, len = .17 }, { 9119990123, from = .45, len = .56 }, { 9119990151, from = .12, len = .35 } }, vol = 3, pitch = { .9, 1.1 }, dist = 80, cd = .8, max = 2, pr = 25 }
S.mob_slime_attack = { ids = { { 9113663393, len = .64, k = 2.37 }, 9113663566, { 9113663579, from = .22, len = .33 } }, vol = .84, pitch = { .9, 1.1 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_slime_hurt = { ids = { 9120590649, 9120590829, 9120590838 }, vol = 3, pitch = { .9, 1.1 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_slime_die = { ids = { { 9120649176, from = .12, len = .18 }, { 9120649397, from = .15, len = .26 }, { 9120649423, from = .11, len = .79 } }, vol = 3, pitch = { .9, 1.1 }, dist = 80, cd = .1, max = 3, pr = 25 }
S.mob_spirit_alert = { ids = { 9114571144, 9114571155, { 9114571307, from = .17, len = 3.5, k = .54 } }, vol = 3, pitch = { .9, 1.1 }, dist = 80, cd = .8, max = 2, pr = 25 }
S.mob_spirit_attack = { ids = { { 9119466680, from = .17 }, { 9119466701, from = .21, len = 3 } }, vol = .84, pitch = { .9, 1.1 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_spirit_hurt = { ids = { 9114572768, 9114571144 }, vol = 3, pitch = { .9, 1.1 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_spirit_die = { ids = { { 9119469505, from = .29, len = 3 }, { 9119469536, from = .33, len = 3, k = .68 }, { 9119469730, from = .54, len = 1.91, k = 1.2 } }, vol = .68, pitch = { .9, 1.1 }, dist = 80, cd = .1, max = 3, pr = 25 }
S.mob_void_alert = { ids = { { 9125909034, k = 1.17 }, 9125909841, 9125910582 }, vol = 1.14, pitch = { .7, .85 }, dist = 80, cd = .8, max = 2, pr = 25 }
S.mob_void_attack = { ids = { { 9126077155, from = 1.16, len = 1.27 }, { 9126077175, from = .47, len = 1.48 } }, vol = .7, pitch = { .7, .85 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_void_hurt = { ids = { { 9113093880, from = .23 }, { 9113095281, from = .18 } }, vol = 1.67, pitch = { .7, .85 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_void_die = { ids = { { 9120275585, from = .28, len = 1.3, k = .67 }, { 9120275593, from = .27, len = 1.3 }, { 9120275818, from = .24, len = 1.71 } }, vol = .78, pitch = { .7, .85 }, dist = 80, cd = .1, max = 3, pr = 25 }
S.mob_boss_alert = { ids = { 9113985596, 9113985598 }, vol = 1.27, pitch = { .75, .85 }, dist = 80, cd = .8, max = 2, pr = 25 }
S.mob_boss_attack = { ids = { { 9125467833, k = .76 }, 9125467848, 9125468112 }, vol = 3, pitch = { .75, .85 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_boss_hurt = { ids = { 9113971433, 9113971531, { 9113971584, k = .79 } }, vol = 2.66, pitch = { .75, .85 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_boss_die = { ids = { { 9116299987, from = .26, len = 3 }, { 9116300008, from = .13, len = 3 } }, vol = .54, pitch = { .75, .85 }, dist = 80, cd = .1, max = 3, pr = 25 }
S.mob_ally_alert = { ids = { { 9120790555, k = .69 }, { 9120790837, k = 1.31 } }, vol = .54, pitch = { .9, 1.1 }, dist = 80, cd = .8, max = 2, pr = 25 }
S.mob_ally_attack = { ids = { { 9120791804, len = 1.02, k = .7 }, { 9120792224, from = .79, k = 1.3 } }, vol = .57, pitch = { .9, 1.1 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_ally_hurt = { ids = { { 9113951479, from = .11, len = 1.97 }, { 9113951565, from = .39, len = .27 } }, vol = .64, pitch = { .9, 1.1 }, dist = 80, cd = .2, max = 3, pr = 25 }
S.mob_ally_die = { ids = { { 9113951479, from = .11, len = 1.97 } }, vol = .57, pitch = { .9, 1.1 }, dist = 80, cd = .1, max = 3, pr = 25 }
-- боссы
S.boss_gnash_roar = { ids = { { 9114624343, from = .12 }, 9114624345 }, vol = 1.63, pitch = { .62, .66 }, dist = 260, cd = 3, max = 1, pr = 80 }
S.boss_foreman_roar = { ids = { 9113985604 }, vol = 1.43, pitch = { .82, .86 }, dist = 260, cd = 3, max = 1, pr = 80 }
S.boss_morwen_roar = { ids = { { 9114037509, from = .69, len = 4.05 } }, vol = .89, pitch = { 1.25, 1.29 }, dist = 260, cd = 3, max = 1, pr = 80 }
S.boss_sekhar_roar = { ids = { { 9114037509, from = .69, len = 4.05 } }, vol = .89, pitch = { .8, .84 }, dist = 260, cd = 3, max = 1, pr = 80 }
S.boss_isgerd_roar = { ids = { { 9125474238, len = 1.17 }, { 9125474518, from = .36, len = 1.64 } }, vol = 1.28, pitch = { .85, .89 }, dist = 260, cd = 3, max = 1, pr = 80 }
S.boss_maggaroth_roar = { ids = { { 9116292530, from = .37 }, { 9116292585, from = .17, len = 3.73 } }, vol = 1.77, pitch = { .72, .76 }, dist = 260, cd = 3, max = 1, pr = 80 }
S.boss_valdrak_roar = { ids = { 9113980512 }, vol = 1.01, pitch = { .68, .72 }, dist = 260, cd = 3, max = 1, pr = 80 }
S.boss_guardian_roar = { ids = { { 9114630822, from = .23, len = 4.62 } }, vol = 1.24, pitch = { .7, .74 }, dist = 260, cd = 3, max = 1, pr = 80 }
S.boss_wb_colossus_roar = { ids = { { 9114298421, from = .34 }, { 9114298666, from = .4, len = .9 } }, vol = 1.49, pitch = { .55, .59 }, dist = 260, cd = 3, max = 1, pr = 80 }
S.boss_wb_drake_roar = { ids = { { 9125474238, len = 1.17 }, { 9125474518, from = .36, len = 1.64 } }, vol = 1.28, pitch = { .65, .69 }, dist = 260, cd = 3, max = 1, pr = 80 }
S.boss_wb_eye_roar = { ids = { { 9113095281, from = .18 }, { 9113093880, from = .23 } }, vol = 3, pitch = { .6, .64 }, dist = 260, cd = 3, max = 1, pr = 80 }
S.boss_wb_jotun_roar = { ids = { { 9116299987, from = .26, len = 4.86 }, { 9116300008, from = .13, len = 3.58 } }, vol = 1.52, pitch = { .6, .64 }, dist = 260, cd = 3, max = 1, pr = 80 }
S.boss_wb_toad_roar = { ids = { 9120086233, 9120086234 }, vol = .92, pitch = { .55, .59 }, dist = 260, cd = 3, max = 1, pr = 80 }
S.boss_wb_treant_roar = { ids = { { 9120880885, from = .09 }, { 9126263691, from = .12 } }, vol = 3, pitch = { .5, .54 }, dist = 260, cd = 3, max = 1, pr = 80 }
S.boss_wb_worm_roar = { ids = { { 9126100404, from = .42, len = 1.9 }, { 9126100173, from = .16, len = 1.55 } }, vol = 2.25, pitch = { .75, .79 }, dist = 260, cd = 3, max = 1, pr = 80 }
-- подземелье
S.trap_spikes = { ids = { { 9119747120, len = .2, k = .24 }, { 9125899412, from = 1.14, len = .74 }, { 9125899419, len = .44 } }, vol = 2.79, pitch = { .95, 1.05 }, dist = 70, cd = .2, max = 3, pr = 40 }
S.trap_gas = { ids = { { 9119991422, from = 1.38 }, { 9119991425, from = .46, len = 1.66 } }, vol = .35, pitch = { .95, 1.05 }, dist = 70, cd = .2, max = 3, pr = 40 }
S.trap_fire = { ids = { { 9114439997, from = .41, len = .55 }, { 9114441443, from = .35, len = .29 }, { 9114441555, from = .4, len = .63 } }, vol = .68, pitch = { .95, 1.05 }, dist = 70, cd = .2, max = 3, pr = 40 }
S.trap_ice = { ids = { { 9114864953, len = .73, k = 1.16 }, { 9114864971, len = .65, k = .84 } }, vol = 1.12, pitch = { .95, 1.05 }, dist = 70, cd = .2, max = 3, pr = 40 }
S.trap_void = { ids = { { 9126077155, from = 1.16, len = 1.27 }, { 9126077175, from = .47, len = 1.48 } }, vol = .79, pitch = { .7, .8 }, dist = 70, cd = .2, max = 3, pr = 40 }
S.trap_blades = { ids = { { 9113449244, len = .22, k = .2 }, { 9126012793, len = .4 }, 9126012986 }, vol = 3, pitch = { .95, 1.05 }, dist = 70, cd = .2, max = 3, pr = 40 }
S.trap_arrow = { ids = { { 9114000843, len = .2 }, 9114000974 }, vol = 1.97, pitch = { .95, 1.05 }, dist = 70, cd = .2, max = 3, pr = 40 }
S.gate = { ids = { { 9116630746, from = .63, len = 1.69, k = .81 }, { 9116630982, from = 1.11, len = 1.24 }, { 9117917120, from = .1, len = 5.65, k = 1.24 } }, vol = 1.7, pitch = { .97, 1.03 }, dist = 90, cd = .1, max = 2, pr = 50 }
S.grate = { ids = { 9114881533, 9114881547, { 9113663019, from = .12, len = 1.64 } }, vol = 3, pitch = { .97, 1.03 }, dist = 90, cd = .1, max = 2, pr = 50 }
S.chest = { ids = { { 9120872434, from = .85, len = .27, k = .7 }, { 9120872441, from = .68, len = 1.59 }, { 9120872456, from = .83, len = 3 } }, vol = 3, pitch = { .97, 1.03 }, dist = 90, cd = .1, max = 2, pr = 50 }
S.shrine = { ids = { { 9125602736, len = 6, k = 1.73 }, { 9116384473, from = .22, len = .95, k = .27 } }, vol = 1.52, pitch = { .97, 1.03 }, dist = 90, cd = .1, max = 2, pr = 50 }
S.seal = { ids = { { 9125626211, from = .2, len = 1.2 }, { 9125626281, from = .24, len = .99 } }, vol = 1.96, pitch = { .97, 1.03 }, dist = 90, cd = .1, max = 2, pr = 50 }
S.portal = { ids = { { 9126102694, from = .13, k = .32 }, { 9126102843, from = .19, k = 1.68 } }, vol = 1.78, pitch = { .97, 1.03 }, dist = 90, cd = .1, max = 2, pr = 50 }
S.teleport = { ids = { { 9116410164, from = .68, len = 1.51, k = .24 }, { 9116420738, from = .13, k = 1.76 } }, vol = 1.7, pitch = { .97, 1.03 }, dist = 90, cd = .1, max = 2, pr = 50 }
S.puzzle_ok = { ids = { { 9114134093, len = 2.45, k = .31 }, { 9119802009, len = .74, k = 1.69 } }, vol = 1.77, pitch = { 1.1, 1.14 }, dist = 90, cd = .1, max = 2, pr = 50 }
S.puzzle_bad = { ids = { { 9113085321, from = .38, len = .5 } }, vol = .91, pitch = { .6, .65 }, dist = 90, cd = .1, max = 2, pr = 50 }
-- шаги
S.step_grass = { ids = { { 9120062559, len = .6 }, { 9120062717, len = .6 }, { 9120062862, len = .6 }, { 9120062863, from = 1.74, len = .19, k = .52 } }, vol = 2.96, pitch = { .85, 1.15 }, dist = 45, cd = .12, max = 4, pr = 5 }
S.step_dirt = { ids = { { 9118686212, k = .78 }, 9118688024, { 9118687051, k = 1.45 } }, vol = 1.97, pitch = { .85, 1.15 }, dist = 45, cd = .12, max = 4, pr = 5 }
S.step_stone = { ids = { { 9118622424, k = 1.6 }, 9118623491, { 9118627392, len = .28, k = .5 } }, vol = .27, pitch = { 1.3, 1.5 }, dist = 45, cd = .12, max = 4, pr = 5 }
S.step_wood = { ids = { { 9120917438, len = .15, k = 1.7 }, { 9120917813, len = .15 }, { 9120886741, k = .84 } }, vol = .32, pitch = { .85, 1.15 }, dist = 45, cd = .12, max = 4, pr = 5 }
S.step_sand = { ids = { { 9118767938, len = .28, k = .84 }, { 9118767941, from = .5, len = .35, k = 1.16 }, { 9118767967, from = .63, len = .57, k = .66 }, { 9118768193, len = .6, k = 4 } }, vol = .26, pitch = { .85, 1.15 }, dist = 45, cd = .12, max = 4, pr = 5 }
S.step_snow = { ids = { { 9126273948, len = .6 }, 9126274119, 9126274134 }, vol = 2.75, pitch = { .85, 1.15 }, dist = 45, cd = .12, max = 4, pr = 5 }
S.step_metal = { ids = { { 9125818616, len = .6 }, { 9125818607, len = .6, k = .44 }, { 9118246310, k = 1.2 } }, vol = .15, pitch = { .85, 1.15 }, dist = 45, cd = .12, max = 4, pr = 5 }
S.step_water = { ids = { { 9117942768, len = .6 }, { 9117943083, len = .6, k = 1.68 }, { 9117943981, len = .6 } }, vol = 1.76, pitch = { .85, 1.15 }, dist = 45, cd = .12, max = 4, pr = 5 }
S.step_ice = { ids = { { 9114025631, from = .19 }, { 9114025813, from = .16, len = .6 }, { 9126274372, k = 1.6 } }, vol = .78, pitch = { 1.3, 1.45 }, dist = 45, cd = .12, max = 4, pr = 5 }
S.step_plate = { ids = { "rbxasset://sounds/action_footsteps_plastic.mp3" }, vol = .4, pitch = { .85, 1.15 }, dist = 45, cd = .12, max = 4, pr = 5 }
-- фон
S.amb_town = { ids = { 9112767169, 9112767175 }, vol = .36, max = 2, bus = "ambient", loop = true, pr = 90 }
S.amb_forest = { ids = { { 9112832081, k = 1.38 }, { 9112832311, k = .62 } }, vol = 1.21, max = 2, bus = "ambient", loop = true, pr = 90 }
S.amb_swamp = { ids = { 9112807844, 9112762863 }, vol = 1, max = 2, bus = "ambient", loop = true, pr = 90 }
S.amb_canyon = { ids = { 9114057104, 9114057128 }, vol = 3, max = 2, bus = "ambient", loop = true, pr = 90 }
S.amb_ice = { ids = { { 9113286969, k = 1.5 }, { 9113203961, k = .5 } }, vol = 2, max = 2, bus = "ambient", loop = true, pr = 90 }
S.amb_ash = { ids = { 9125443744, 9125443949 }, vol = .52, max = 2, bus = "ambient", loop = true, pr = 90 }
S.amb_isles = { ids = { { 9125438322, k = .2 }, { 9113323313, k = 1.89 } }, vol = .84, max = 2, bus = "ambient", loop = true, pr = 90 }
S.amb_cave = { ids = { 9113731775, 9113731786 }, vol = .6, max = 2, bus = "ambient", loop = true, pr = 90 }
S.amb_mine = { ids = { { 9112903101, k = 1.67 }, { 9113732046, k = .33 } }, vol = 1.8, max = 2, bus = "ambient", loop = true, pr = 90 }
S.amb_crypt = { ids = { { 9125439864, k = .54 }, { 9112775375, k = 1.46 } }, vol = 1, max = 2, bus = "ambient", loop = true, pr = 90 }
S.amb_tomb = { ids = { 9113732197, 9114228918 }, vol = .82, max = 2, bus = "ambient", loop = true, pr = 90 }
S.amb_forge = { ids = { { 9112780438, k = 1.49 }, { 9118747525, k = .51 } }, vol = 1.78, max = 2, bus = "ambient", loop = true, pr = 90 }
S.amb_void = { ids = { { 9119392328, k = .82 }, { 9114353374, k = 1.18 } }, vol = .63, max = 2, bus = "ambient", loop = true, pr = 90 }
S.rain = { ids = { 9112793691, 9112793871 }, vol = 1.63, max = 2, bus = "ambient", loop = true, pr = 90 }
S.thunder = { ids = { { 9120016021, from = .19, len = 6, k = 1.48 }, { 9120016037, len = 6 }, { 9120016241, from = .31, len = 6 } }, vol = 1.17, pitch = { .97, 1.03 }, dist = 90, cd = .1, max = 2, pr = 50 }
-- музыка
S.title = { ids = { 1836104040 }, vol = .43, max = 2, bus = "music", loop = true, pr = 100 }
S.town = { ids = { { 1845223244, k = 1.35 }, 1839883317, { 9042496567, k = .84 } }, vol = .48, max = 2, bus = "music", loop = true, pr = 100 }
S.forest = { ids = { { 1848132434, k = .5 }, { 1841595283, k = 1.5 } }, vol = .94, max = 2, bus = "music", loop = true, pr = 100 }
S.swamp = { ids = { 1836995565, 1844418746 }, vol = .78, max = 2, bus = "music", loop = true, pr = 100 }
S.canyon = { ids = { { 9042165005, k = .44 }, { 9045015792, k = 1.56 } }, vol = 1.89, max = 2, bus = "music", loop = true, pr = 100 }
S.ice = { ids = { 1837248701, 1841460294 }, vol = .48, max = 2, bus = "music", loop = true, pr = 100 }
S.ash = { ids = { { 1838311778, k = 1.51 }, { 1836916028, k = .49 } }, vol = .9, max = 2, bus = "music", loop = true, pr = 100 }
S.isles = { ids = { 1841928112, 1837268389 }, vol = .78, max = 2, bus = "music", loop = true, pr = 100 }
S.dungeon = { ids = { 1843502206 }, vol = .33, max = 2, bus = "music", loop = true, pr = 100 }
S.dungeon2 = { ids = { 1843821151 }, vol = 2.19, max = 2, bus = "music", loop = true, pr = 100 }
S.dungeon3 = { ids = { 1836917072 }, vol = 1.7, max = 2, bus = "music", loop = true, pr = 100 }
S.void = { ids = { { 1842083875, k = 1.43 }, { 1836916274, k = .57 } }, vol = 1.47, max = 2, bus = "music", loop = true, pr = 100 }
S.boss1 = { ids = { 1836763507 }, vol = .76, max = 2, bus = "music", loop = true, pr = 100 }
S.boss2 = { ids = { 1836763514 }, vol = .51, max = 2, bus = "music", loop = true, pr = 100 }
S.boss3 = { ids = { 1847618290, 1843011412 }, vol = .5, max = 2, bus = "music", loop = true, pr = 100 }
S.boss4 = { ids = { 1838617399 }, vol = .39, max = 2, bus = "music", loop = true, pr = 100 }
S.victory = { ids = { 1845353984 }, vol = .39, max = 2, bus = "music", pr = 100 }
S.defeat = { ids = { 1844306650 }, vol = .65, max = 2, bus = "music", pr = 100 }

-- запасные имена: то, чего нет отдельно, звучит похожим
Sounds.alias = {
	cast_phys = "cast_earth", fly_phys = "fly_wind", boom_phys = "boom_earth", zone_phys = "zone_earth",
	step_mud = "step_water", step_rock = "step_stone", step_cloth = "step_grass",
}

--- Запись по имени с учётом запасных имён (и «boss_boss_x_roar» → «boss_x_roar»). Возвращает запись, настоящее имя.
function Sounds.get(name: string)
	if not S[name] then
		name = Sounds.alias[name] or string.gsub(name, "^boss_boss_", "boss_")
	end
	return S[name], name
end
return Sounds
