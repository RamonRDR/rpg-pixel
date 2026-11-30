import Phaser from 'phaser';
import { xpToNext } from '../data/progression';
import type { GameScene } from './GameScene';

export class UIScene extends Phaser.Scene {
  private text!: Phaser.GameObjects.Text;
  private bars!: Phaser.GameObjects.Graphics;

  constructor() {
    super('UI');
  }

  create() {
    this.bars = this.add.graphics();
    this.text = this.add.text(12, 10, '', { fontFamily: 'monospace', fontSize: '16px', color: '#ffffff' });
    this.add.text(12, this.scale.height - 28, 'WASD/Setas: andar   ESPAÇO: atacar', {
      fontFamily: 'monospace', fontSize: '14px', color: '#cbd5e1',
    });
  }

  update() {
    const p = (this.scene.get('Game') as GameScene).player;
    if (!p) return;
    const need = xpToNext(p.stats.level);
    this.text.setText(`Nível ${p.stats.level}   HP ${p.hp}/${p.stats.maxHp}   XP ${p.xp}/${need}`);
    this.bars.clear();
    this.bars.fillStyle(0x000000, 0.6).fillRect(12, 32, 204, 18);
    this.bars.fillStyle(0xef4444).fillRect(14, 34, 200 * (p.hp / p.stats.maxHp), 6);
    this.bars.fillStyle(0xfacc15).fillRect(14, 42, 200 * (p.xp / need), 6);
  }
}
