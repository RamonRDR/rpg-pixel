import Phaser from 'phaser';
import { MAP_H, MAP_W, TILE, ZOOM } from '../config';
import { MONSTERS } from '../data/progression';
import { Monster } from '../entities/Monster';
import { Player } from '../entities/Player';

const MAX_MONSTERS = 12;

export class GameScene extends Phaser.Scene {
  player!: Player;
  private monsters!: Phaser.Physics.Arcade.Group;
  private walls!: Phaser.Physics.Arcade.StaticGroup;
  private keys!: Record<'up' | 'down' | 'left' | 'right' | 'w' | 'a' | 's' | 'd' | 'attack', Phaser.Input.Keyboard.Key>;

  constructor() {
    super('Game');
  }

  create() {
    this.buildMap();

    this.player = new Player(this, (MAP_W * TILE) / 2, (MAP_H * TILE) / 2);
    this.monsters = this.physics.add.group({ runChildUpdate: false });
    for (let i = 0; i < 8; i++) this.spawnMonster();
    this.time.addEvent({ delay: 4000, loop: true, callback: () => this.spawnMonster() });

    this.physics.add.collider(this.player, this.walls);
    this.physics.add.collider(this.monsters, this.walls);
    this.physics.add.collider(this.monsters, this.monsters);
    this.physics.add.overlap(this.player, this.monsters, (_p, m) => this.hitPlayer(m as unknown as Monster));

    this.physics.world.setBounds(0, 0, MAP_W * TILE, MAP_H * TILE);
    this.cameras.main.setBounds(0, 0, MAP_W * TILE, MAP_H * TILE).setZoom(ZOOM).startFollow(this.player, true);

    const K = Phaser.Input.Keyboard.KeyCodes;
    this.keys = this.input.keyboard!.addKeys({
      up: K.UP, down: K.DOWN, left: K.LEFT, right: K.RIGHT,
      w: K.W, a: K.A, s: K.S, d: K.D, attack: K.SPACE,
    }) as typeof this.keys;

    this.scene.launch('UI');
  }

  update(time: number) {
    const k = this.keys;
    const dir = new Phaser.Math.Vector2(
      Number(k.right.isDown || k.d.isDown) - Number(k.left.isDown || k.a.isDown),
      Number(k.down.isDown || k.s.isDown) - Number(k.up.isDown || k.w.isDown),
    );
    this.player.move(dir);
    if (k.attack.isDown) this.attack(time);

    const target = new Phaser.Math.Vector2(this.player.x, this.player.y);
    for (const m of this.monsters.getChildren() as unknown as Monster[]) m.think(target, time);

    this.player.setAlpha(time < this.player.invulnerableUntil ? 0.5 : 1);
  }

  private buildMap() {
    this.walls = this.physics.add.staticGroup();
    const rng = new Phaser.Math.RandomDataGenerator(['rpg-pixel']);
    for (let y = 0; y < MAP_H; y++) {
      for (let x = 0; x < MAP_W; x++) {
        const px = x * TILE + TILE / 2;
        const py = y * TILE + TILE / 2;
        this.add.image(px, py, 'grass');
        const border = x === 0 || y === 0 || x === MAP_W - 1 || y === MAP_H - 1;
        const nearCenter = Math.abs(x - MAP_W / 2) < 4 && Math.abs(y - MAP_H / 2) < 4;
        if (border || (!nearCenter && rng.frac() < 0.05)) this.walls.create(px, py, 'wall');
      }
    }
  }

  private spawnMonster() {
    if (this.monsters.countActive() >= MAX_MONSTERS) return;
    const type = Math.random() < 0.7 ? MONSTERS.slime : MONSTERS.bat;
    let x = 0, y = 0;
    do {
      x = Phaser.Math.Between(2, MAP_W - 3) * TILE;
      y = Phaser.Math.Between(2, MAP_H - 3) * TILE;
    } while (this.player && Phaser.Math.Distance.Between(x, y, this.player.x, this.player.y) < 120);
    this.monsters.add(new Monster(this, x, y, type));
  }

  private attack(time: number) {
    const p = this.player;
    if (time < p.nextAttackAt) return;
    p.nextAttackAt = time + 350;

    const hx = p.x + p.facing.x * 12;
    const hy = p.y + p.facing.y * 12;
    const slash = this.add.image(hx, hy, 'slash');
    this.tweens.add({ targets: slash, alpha: 0, duration: 150, onComplete: () => slash.destroy() });

    for (const m of this.monsters.getChildren() as unknown as Monster[]) {
      if (Phaser.Math.Distance.Between(hx, hy, m.x, m.y) > 14) continue;
      m.hp -= p.stats.attack;
      m.hurtUntil = time + 200;
      m.setTint(0xff6666);
      this.time.delayedCall(80, () => m.active && m.clearTint());
      this.physics.velocityFromRotation(Phaser.Math.Angle.Between(p.x, p.y, m.x, m.y), 160, m.body!.velocity);
      this.floatText(m.x, m.y - 8, `-${p.stats.attack}`, '#ffffff');
      if (m.hp <= 0) this.killMonster(m);
    }
  }

  private killMonster(m: Monster) {
    this.floatText(m.x, m.y - 14, `+${m.kind.xp} XP`, '#fde047');
    const ups = this.player.gainXp(m.kind.xp);
    if (ups > 0) this.floatText(this.player.x, this.player.y - 16, `LEVEL ${this.player.stats.level}!`, '#38bdf8');
    m.destroy();
  }

  private hitPlayer(m: Monster) {
    const p = this.player;
    if (this.time.now < p.invulnerableUntil) return;
    p.hp -= m.kind.attack;
    p.invulnerableUntil = this.time.now + 800;
    this.floatText(p.x, p.y - 10, `-${m.kind.attack}`, '#f87171');
    this.cameras.main.shake(100, 0.004);
    if (p.hp <= 0) {
      // Morreu: volta ao centro com vida cheia e perde o XP do nível atual
      p.hp = p.stats.maxHp;
      p.xp = 0;
      p.setPosition((MAP_W * TILE) / 2, (MAP_H * TILE) / 2);
      this.floatText(p.x, p.y - 16, 'Você morreu!', '#f87171');
    }
  }

  private floatText(x: number, y: number, msg: string, color: string) {
    const t = this.add.text(x, y, msg, { fontFamily: 'monospace', fontSize: '8px', color, resolution: 4 }).setOrigin(0.5);
    this.tweens.add({ targets: t, y: y - 12, alpha: 0, duration: 700, onComplete: () => t.destroy() });
  }
}
