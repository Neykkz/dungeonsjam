# Противники Dungeons Jam

В проекте 9 типов противников и 8 отдельных сцен мобов. Король слизней использует сцену обычного слизня с включённым режимом босса.

| Противник | Сцена моба | Где появляется сейчас |
| --- | --- | --- |
| Слизень | [slime.tscn](entities/slime/slime.tscn) | Обычные боевые комнаты арены |
| Огненный маг | [fire_mage.tscn](entities/fire_mage/fire_mage.tscn) | Обычные боевые комнаты арены |
| Призрак | [ghost.tscn](entities/ghost.tscn) | Подкрепление на арене начиная с третьей комнаты |
| Паук | [spider.tscn](entities/spider/spider.tscn) | Подкрепление на арене начиная с третьей комнаты |
| Паук с паутиной-нитью | [thread_spider.tscn](entities/thread_spider/thread_spider.tscn) | Подкрепление в последней боевой комнате перед магазином |
| Красный маг | [red_mage.tscn](entities/red_mage/red_mage.tscn) | Подкрепление через [настройку волны](entities/red_mage/red_mage_spawn.tres), атакует сосулькой |
| Рыцарь Экскалибура | [excalibur_knight.tscn](entities/excalibur_knight/excalibur_knight.tscn) | В шестой комнате арены, пока Экскалибур не разблокирован |
| Сундук-мимик | [mimic.tscn](entities/mimic/mimic.tscn) | Из сундука при выпадении 1 на кубике |
| Король слизней | [slime.tscn](entities/slime/slime.tscn), `is_boss = true` | Финальный босс. Флаг выставляется до добавления моба в дерево сцены |

Появлением противников на арене управляет [arena.gd](locations/arena/arena.gd), появлением мимика — [chest.gd](interactables/chest.gd).
