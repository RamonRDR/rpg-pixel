import Phaser from 'phaser';
import { statsForLevel, xpToNext, type HeroStats } from '../data/progression';

export class Player extends Phaser.Physics.Arcade.Sprite {
  stats: HeroStats = statsForLevel(1);
  hp = this.stats.maxHp;
  xp = 0;
  facing = new Phaser.Math.Vector2(0, 1);
  invulnerableUntil = 0;
  nextAttackAt = 0;

  constructor(scene: Phaser.Scene, x: number, y: number) {
    super(scene, x, y, 'hero');
    scene.add.existing(this);
    scene.physics.add.existing(this);
    this.setCollideWorldBounds(true);
  }

  move(dir: Phaser.Math.Vector2) {
    if (dir.lengthSq() > 0) {
      dir.normalize();
      this.facing.copy(dir);
    }
    this.setVelocity(dir.x * this.stats.speed, dir.y * this.stats.speed);
  }

  /** Retorna quantos níveis subiu. */
  gainXp(amount: number): number {
    this.xp += amount;
    let ups = 0;
    while (this.xp >= xpToNext(this.stats.level)) {
      this.xp -= xpToNext(this.stats.level);
      this.stats = statsForLevel(this.stats.level + 1);
      this.hp = this.stats.maxHp;
      ups++;
    }
    return ups;
  }
}
