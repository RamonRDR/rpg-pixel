import Phaser from 'phaser';
import type { MonsterType } from '../data/progression';

export class Monster extends Phaser.Physics.Arcade.Sprite {
  hp: number;
  hurtUntil = 0;

  constructor(scene: Phaser.Scene, x: number, y: number, readonly kind: MonsterType) {
    super(scene, x, y, kind.key);
    this.hp = kind.hp;
    scene.add.existing(this);
    scene.physics.add.existing(this);
  }

  think(target: Phaser.Math.Vector2, time: number) {
    if (time < this.hurtUntil) return; // está sofrendo knockback
    const dist = Phaser.Math.Distance.Between(this.x, this.y, target.x, target.y);
    if (dist < this.kind.aggroRange) {
      this.scene.physics.moveTo(this, target.x, target.y, this.kind.speed);
    } else {
      this.setVelocity(0, 0);
    }
  }
}
