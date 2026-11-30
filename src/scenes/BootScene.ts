import Phaser from 'phaser';
import { TILE } from '../config';

/**
 * Gera texturas provisórias (placeholders). Quando os sprites do PixelLab
 * chegarem em public/assets/, troque por this.load.spritesheet(...) no preload.
 */
export class BootScene extends Phaser.Scene {
  constructor() {
    super('Boot');
  }

  create() {
    this.rect('hero', 12, 14, 0x3b82f6, 0x1e3a8a);
    this.rect('slime', 12, 10, 0x22c55e, 0x14532d);
    this.rect('bat', 12, 8, 0xa855f7, 0x581c87);
    this.rect('grass', TILE, TILE, 0x2f5d3a, 0x2a5434);
    this.rect('wall', TILE, TILE, 0x57534e, 0x292524);
    this.rect('slash', 14, 14, 0xfef08a, 0xfef08a, 0.6);
    this.scene.start('Game');
  }

  private rect(key: string, w: number, h: number, fill: number, border: number, alpha = 1) {
    const g = this.add.graphics();
    g.fillStyle(border, alpha).fillRect(0, 0, w, h);
    g.fillStyle(fill, alpha).fillRect(1, 1, w - 2, h - 2);
    g.generateTexture(key, w, h);
    g.destroy();
  }
}
