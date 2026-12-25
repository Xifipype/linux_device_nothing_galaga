// SPDX-License-Identifier: GPL-2.0-only
/*
 * SGM37864 / OCP81375 Dual Flash/Torch LED driver (I2C @ 0x63)
 * Used on Nothing CMF Phone 2 Pro (galaga / MT6878).
 */

#include <linux/delay.h>
#include <linux/gpio/consumer.h>
#include <linux/i2c.h>
#include <linux/leds.h>
#include <linux/module.h>
#include <linux/mutex.h>
#include <linux/of.h>
#include <linux/regmap.h>

#define SGM37864_REG_ENABLE		0x01
#define SGM37864_REG_LED0_TORCH_BR	0x05
#define SGM37864_REG_LED1_TORCH_BR	0x06
#define SGM37864_REG_FLAG1		0x0a
#define SGM37864_REG_FLAG2		0x0b
#define SGM37864_REG_ID			0x0c

#define SGM37864_MODE_SHDN		0x00
#define SGM37864_MODE_TORCH		0x08
#define SGM37864_LED0_EN		BIT(0)
#define SGM37864_LED1_EN		BIT(1)

#define SGM37864_MAX_TORCH_LEVEL	6	/* stock-safe gentle torch (~50 mA total on OCP81375) */

struct sgm37864_led {
	struct led_classdev cdev;
	struct regmap *regmap;
	struct gpio_desc *hwen_gpio;
	struct mutex lock;
	bool enabled;
};

static const struct regmap_config sgm37864_regmap_config = {
	.reg_bits = 8,
	.val_bits = 8,
	.max_register = 0x0f,
	.cache_type = REGCACHE_NONE,
};

static int sgm37864_brightness_set(struct led_classdev *cdev,
				   enum led_brightness brightness)
{
	struct sgm37864_led *led = container_of(cdev, struct sgm37864_led, cdev);
	unsigned int level = min_t(unsigned int, brightness, SGM37864_MAX_TORCH_LEVEL);
	int ret = 0;

	mutex_lock(&led->lock);

	if (level == 0) {
		if (led->enabled) {
			regmap_write(led->regmap, SGM37864_REG_ENABLE, SGM37864_MODE_SHDN);
			if (led->hwen_gpio)
				gpiod_set_value_cansleep(led->hwen_gpio, 0);
			led->enabled = false;
		}
		goto out;
	}

	if (!led->enabled) {
		if (led->hwen_gpio) {
			gpiod_set_value_cansleep(led->hwen_gpio, 1);
			usleep_range(2000, 3000);
		}
		led->enabled = true;
	}

	ret = regmap_write(led->regmap, SGM37864_REG_LED0_TORCH_BR, level);
	if (!ret)
		ret = regmap_write(led->regmap, SGM37864_REG_LED1_TORCH_BR, level);
	if (!ret)
		ret = regmap_write(led->regmap, SGM37864_REG_ENABLE,
				   SGM37864_MODE_TORCH | SGM37864_LED0_EN | SGM37864_LED1_EN);

out:
	mutex_unlock(&led->lock);
	return ret;
}

static int sgm37864_probe(struct i2c_client *client)
{
	struct device *dev = &client->dev;
	struct sgm37864_led *led;
	unsigned int id = 0;
	int ret;

	led = devm_kzalloc(dev, sizeof(*led), GFP_KERNEL);
	if (!led)
		return -ENOMEM;

	mutex_init(&led->lock);
	led->regmap = devm_regmap_init_i2c(client, &sgm37864_regmap_config);
	if (IS_ERR(led->regmap))
		return PTR_ERR(led->regmap);

	led->hwen_gpio = devm_gpiod_get_optional(dev, "hwen", GPIOD_OUT_LOW);
	if (IS_ERR(led->hwen_gpio))
		return dev_err_probe(dev, PTR_ERR(led->hwen_gpio),
				     "Failed to get hwen GPIO\n");

	/* Wake briefly to verify chip presence, then park in shutdown */
	if (led->hwen_gpio) {
		gpiod_set_value_cansleep(led->hwen_gpio, 1);
		usleep_range(2000, 3000);
	}
	ret = regmap_read(led->regmap, SGM37864_REG_ID, &id);
	regmap_write(led->regmap, SGM37864_REG_ENABLE, SGM37864_MODE_SHDN);
	if (led->hwen_gpio)
		gpiod_set_value_cansleep(led->hwen_gpio, 0);

	if (ret)
		return dev_err_probe(dev, ret, "Failed to read SGM37864 ID\n");

	dev_info(dev, "SGM37864/OCP81375 flash LED detected (id=0x%02x)\n", id);

	led->cdev.name = "white:flash";
	led->cdev.max_brightness = SGM37864_MAX_TORCH_LEVEL;
	led->cdev.brightness_set_blocking = sgm37864_brightness_set;

	return devm_led_classdev_register(dev, &led->cdev);
}

static const struct of_device_id sgm37864_of_match[] = {
	{ .compatible = "sgmicro,sgm37864" },
	{ .compatible = "mediatek,sgm37864" },
	{ .compatible = "mediatek,ocp81375" },
	{ }
};
MODULE_DEVICE_TABLE(of, sgm37864_of_match);

static struct i2c_driver sgm37864_driver = {
	.driver = {
		.name = "leds-sgm37864",
		.of_match_table = sgm37864_of_match,
	},
	.probe = sgm37864_probe,
};
module_i2c_driver(sgm37864_driver);

MODULE_DESCRIPTION("SGM37864/OCP81375 Torch/Flash LED driver");
MODULE_LICENSE("GPL");
