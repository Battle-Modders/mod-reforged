# Run with: python -m unittest discover .github/scripts
import unittest

from check_images import find_problems, read_sprites, read_vanilla_names

IMAGES = {
    'gfx/skills/rf_x.png', 'gfx/skills/rf_x_sw.png', 'gfx/ui/icons/warning.png', 'gfx/ui/items/tools/rf_bomb_01.png',
    'gfx/ui/backgrounds/rf_old_swordmaster_background.png',
}
SPRITES = {'rf_x_effect', 'rf_c_01', 'active_30'}


class CheckImages(unittest.TestCase):
    def check(self, text, *expected):
        """Expected are parts of the messages, in order. None is a name that was checked and is right."""
        found = [problem for _, problem in find_problems(text, IMAGES, SPRITES)]
        self.assertEqual(len(found), len(expected), found)
        for problem, part in zip(found, expected):
            if part is None:
                self.assertIsNone(problem)
            else:
                self.assertIn(part, problem or '')

    def test_accepts_all_ways_to_write_a_path(self):
        for path in 'skills/rf_x.png', '/ui/icons/warning.png', 'gfx/ui/icons/warning.png', 'tools/rf_bomb_01.png':
            self.check(f'this.m.Icon = "{path}";', None)
        self.check('"<img src=\'coui://gfx/skills/rf_x.png\'/>"', None)
        self.check('"[img]gfx/skills/rf_x.png[/img] [imgtooltip=mod_msu.Img/gfx/ui/icons/warning.png]"', None, None)

    def test_reports_images_that_do_not_exist(self):
        self.check('icon = "ui/backgrounds/ptr_old_swordmaster_background.png",', 'does not exist')
        for path in 'skills/rf_X.png', 'skills//rf_x.png', 'skills/rf_x.PNG', 'icons/warning.png', 'xgfx/skills/rf_x.png':
            self.check(f'local a = "{path}";', 'does not exist')

    def test_icons_are_paths_that_end_in_png(self):
        self.check('this.m.Icon = "rf_x_effect";', 'has no /') # even though this sprite exists
        self.check('this.m.IconDisabled = "skills/rf_x";', 'does not end in .png')
        self.check('icon = "skills/rf_x.pngg"', 'does not end in .png')

    def test_checks_the_parts_of_joined_names(self):
        self.check('this.m.Icon = "tools/rf_bomb_" + variant + ".png";', None, None)
        self.check('this.m.Icon = "tools/rf_bom_" + variant + "_70x70.png";', 'no image ends with', 'no image starts with')
        self.check('body.setBrush("rf_c_" + variant); body.setBrush("rf_d_" + variant);', None, 'no sprite starts with')
        self.check('format("ui/orientation/%s.png", name)')

    def test_checks_sprites(self):
        self.check('this.m.Overlay = "rf_x_effect"; this.spawnIcon("active_30", tile);', None, None)
        self.check('this.m.IconMini = "rf_missing";', 'does not exist')
        self.check('this.m.Overlay = "rf_X_effect";', 'does not exist')
        self.check('this.m.Overlay = "skills/rf_x";', 'without a /')
        self.check('this.m.Overlay = "rf_x.png";', None, 'without a /') # an image ends with this name

    def test_knows_the_fields_and_functions_with_sprites(self):
        for code in (
            'this.m.Body = "{}";', 'this.m.ConfidentMoraleBrush = "{}";', 'this.m.RF_DropIcon = "{}";', 'Figure = "{}",',
            '::Tactical.spawnIconEffect("{}", tile);', '::Tactical.spawnProjectileEffect("{}", a, b);', 'tile.setDecal("{}");',
        ):
            self.check(code.format('rf_x_effect'), None)
            self.check(code.format('rf_missing'), 'does not exist')

    def test_ignores_names_of_layers(self):
        self.check('local sprite = "rf_cape"; this.addSprite("rf_cape"); this.getSprite("rf_cape");')

    def test_ignores_comments_but_not_strings_with_slashes(self):
        self.check('this.m.Icon = "skills/rf_x.png"; // TODO: skills/rf_new.png', None)
        self.check('/* this.m.Overlay = "rf_old";\n"skills/rf_old.png" */ this.m.Overlay = "rf_x_effect";', None)
        self.check('local a = "http://b"; this.m.Overlay = "rf_missing";', 'does not exist')
        self.check('local a = \'"\'; // "skills/rf_old.png"')

    def test_keeps_the_line_numbers(self):
        text = '/* a\nb */\nlocal c = @"d\n// e";\nthis.m.Overlay = "rf_missing";'
        self.assertEqual([number for number, _ in find_problems(text, IMAGES, SPRITES)], [5])

    def test_ignores_marked_lines(self):
        self.check('{ Icon = "player_01_orientation" }, // check-images: ignore\nthis.m.Overlay = "rf_missing"; //check-images: ignore')
        self.check('this.m.Overlay = "rf_missing"; // ignore', 'does not exist')

    def test_counts_sprites_without_an_id(self):
        self.assertEqual(read_sprites('<brush><sprite id="a"/><sprite img="b.png"/></brush>'), ({'a'}, 1))

    def test_reads_the_vanilla_names(self):
        images, sprites = read_vanilla_names()
        self.assertIn('gfx/ui/icons/regular_damage.png', images)
        self.assertIn('figure_skeleton_03', sprites)


if __name__ == '__main__':
    unittest.main()
