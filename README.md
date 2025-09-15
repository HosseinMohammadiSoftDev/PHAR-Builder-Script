# PHAR Builder — Documentation

این مستند شرح کاملِ اسکریپت `build_phar.sh` (نسخهٔ توی پروژه) و روش استفاده از PHAR برای **ماژول‌های لاراول** را می‌دهد. هدف: تبدیل بخش/ماژول‌های پروژه به آرشیو PHAR قابل توزیع، طوری که بقیهٔ اپ (storage, cache, vendor, config و...) روی فایل‌سیستم معمول بمانند و فقط کد ماژول‌ها داخل PHAR قرار بگیرد.

---

## خلاصه (Overview)

این اسکریپت یک پروژهٔ PHP/لاراول را به یک فایل PHAR تبدیل می‌کند. از کاربردهای معمول:

* فشرده‌سازی و توزیع کد به صورت یک فایل واحد.
* محافظت نسبی سورس (کد داخل PHAR کمتر قابل دسترسی مستقیم است).
* توزیع ماژول‌ها به صورت بستهٔ خواندنی (read-only) در پروژه‌های لاراول.

> توجه: PHAR **قابل نوشتن نیست**. بنابراین تمام پوشه‌هایی که لاراول لازم است روی آن‌ها بنویسد (مثل `storage/` و `bootstrap/cache`) باید **خارج PHAR** نگه داشته شوند.

---

## فایل اسکریپت (what it does)

اسکریپت اصلی (`build_phar.sh`) مراحل زیر را انجام می‌دهد:

1. یک دایرکتوری موقّت می‌سازد.
2. پروژه را به دایرکتوری موقّت کپی می‌کند (با `rsync`) و فایل/پوشه‌هایی که نباید داخل PHAR باشند را مستثنی می‌کند (`.env`, `.git`, `storage`, `node_modules`, ...).
3. فایل `.env` را حذف می‌کند (برای جلوگیری از نشت اطلاعات).
4. یک فایل PHP سازندهٔ PHAR (`create_phar.php`) می‌سازد و آن را اجرا می‌کند تا PHAR با `Phar::buildFromDirectory()` ساخته شود.
5. یک *stub* ساده در PHAR قرار می‌دهد که بتواند برای CLI (`artisan`) و وب (`public/index.php`) کار کند.

اسکریپت نمونه در ریپو (بخشی که استفاده می‌کنید):

```bash
#!/usr/bin/env bash
# build_phar.sh
# Usage: ./build_phar.sh <project_dir> <output_phar>
# ...
```

(اسکریپت کامل در ریپوی شما قرار دارد.)

---

## مثال: snippet برای بارگذاری ماژول‌ها از PHAR

فرض کنید فایل PHAR را به نام `module.phar` کنار پروژه‌تان قرار داده‌اید. برای اینکه لاراول کلاس‌های namespace `Modules\` را از داخل PHAR لود کند، می‌توانید این کد را در `bootstrap/app.php` یا در یک سرویس‌پروایدر اولیه اضافه کنید:

```php
// bootstrap/app.php (قسمت بالا، بعد از autoload)
$pharPath = dirname(__DIR__) . '/module.phar';

if (file_exists($pharPath)) {
    // Composer autoload
    $loader = require __DIR__.'/../vendor/autoload.php';

    // Tell composer loader to look for "Modules\" classes inside the PHAR
    $loader->addPsr4('Modules\\', "phar://{$pharPath}/");
}
```

این کار باعث می‌شود هر زمان PHP خواست کلاسی با namespace `Modules\...` را لود کند، ابتدا در داخل PHAR به دنبال فایل آن بگردد.

---

## مثال ServiceProvider که resources را از PHAR بارگذاری می‌کند

اگر ماژول view یا route و config دارد، داخل سرویس‌پروایدر ماژول از مسیر `phar://` استفاده کنید:

```php
namespace Modules\Blog;

use Illuminate\Support\ServiceProvider;

class BlogServiceProvider extends ServiceProvider
{
    public function boot()
    {
        $pharPath = base_path('module.phar');

        // load routes
        $this->loadRoutesFrom("phar://{$pharPath}/Blog/routes/web.php");

        // load views
        $this->loadViewsFrom("phar://{$pharPath}/Blog/Resources/views", 'blog');

        // merge config
        $this->mergeConfigFrom("phar://{$pharPath}/Blog/Config/config.php", 'blog');
    }
}
```

نکته: نام و ساختار دایرکتوری داخل PHAR باید دقیقا مطابق با namespace و ساختار ماژول باشد.

---

## نحوهٔ استفاده (Usage)

### ساخت PHAR

از ریشهٔ پروژه، اسکریپت را اجرا کنید:

```bash
chmod +x build_phar.sh
./build_phar.sh /path/to/your/project /path/to/output/module.phar
```

اگر خروجی تنها یک دایرکتوری بود، اسم PHAR را مانند `/path/to/output/` ندهید — مسیر کامل فایل خروجی لازم است.

### قرار دادن PHAR در پروژه

فایل `module.phar` را در کنار `composer.json` یا هر جای دیگری که `bootstrap/app.php` می‌شناسد قرار دهید. سپس کد بالا را در `bootstrap/app.php` اضافه کنید یا یک ServiceProvider اولیه بسازید که این کد را انجام دهد.

### اجرای artisan / وب

* CLI (artisan): با توجه به اینکه فقط ماژول‌ها در PHAR هستند و خود `artisan` بیرون است، شما معمولاً از `php artisan` همانند قبل استفاده می‌کنید و لاراول کلاس‌های ماژول را از داخل PHAR لود می‌کند.
* اگر کل اپ را به PHAR بسته باشید (نه اینجا)، می‌توانید PHAR را اجرا کنید:

  ```bash
  php app.phar list
  ```

  ولی توجه کنید این حالت به تنظیمات stub و استخراج موقت نیاز دارد.

---

## نکات و ملاحظات مهم

* **PHAR Read-only**: داخل PHAR نمی‌توانید فایل بنویسید؛ پس `storage/`, `bootstrap/cache/`, و فایل‌های لاگ باید بیرون از PHAR باشند.

* **symlinkها**: اگر در پروژه symlinkهایی وجود دارد که به خارج از دایرکتوری build اشاره می‌کنند، هنگام ساخت PHAR ممکن است خطا بگیرید. قبل از build، لینک‌ها را حذف یا resolve کنید.

* **ایمن‌سازی stub**: حتما stub باید `__HALT_COMPILER();` در *بیرونی‌ترین scope* و در انتهای stub داشته باشد. اگر اینطور نباشد، خطای `__HALT_COMPILER() can only be used from the outermost scope` خواهید گرفت.

* **Autoload**: نگه داشتن `Modules\` در `composer.json` برای توسعه محلی مفید است. برای production که از PHAR استفاده می‌کنید، کامپوزر autoload را با `addPsr4` به مسیر `phar://.../` اشاره دهید.

* **Composer scripts**: اگر پروژه در هنگام `composer install` از hooks مانند `package:discover` استفاده می‌کند، در محیط build بهتر است از `--no-scripts` استفاده کنید یا قبل از اجرای اسکریپت‌ها `bootstrap/cache` و `storage` را ایجاد و writable کنید.

* **حجم و بهینه‌سازی**: PHAR شامل `vendor` می‌شود (در صورت کپی شدن). اگر می‌خواهید PHAR کوچکتر باشد، می‌توانید vendor را بیرون نگاه دارید و فقط ماژول‌های خود را داخل PHAR بگذارید.

---

## رفع مشکلات شایع (Troubleshooting)

* `__HALT_COMPILER() can only be used from the outermost scope` → مطمئن شوید stub در سطح global و با `__HALT_COMPILER();` در آخر نوشته شده است.

* `phar error: "artisan" is not a file in phar` → بررسی کنید که هنگام ساخت PHAR، فایل `artisan` یا هر entrypoint که انتظار دارید داخل ریشهٔ PHAR اضافه شود (یا مسیر stub را به مسیر واقعی داخل PHAR تغییر دهید).

* `Failed to open stream: phar error: open mode append not supported` → دارید سعی می‌کنید درون PHAR بنویسید (مثلاً لاگ). مسیرهای لاگ/کش باید بیرون PHAR باشند یا تنظیمات logging را به بیرون هدایت کنید.

---

## پیشنهادات برای بهتر کردن اسکریپت

* **Resolve symlinks**: قبل از `Phar::buildFromDirectory()` همهٔ symlinkها را پاک یا به کپی تبدیل کنید.
* **Externalize writable dirs**: قابلیتِ ایجاد خودکار پوشه‌های writable (مثلاً در `/var/tmp/yourapp-storage`) و بازنویسی مسیر `storage_path()` در stub یا در زمان bootstrap.
* **Signing**: افزودن امضای OpenSSL به PHAR برای اطمینان از صحت فایل.
* **Selective build**: گزینهٔ CLI برای ساخت فقط `Modules/ModuleName` به صورت PHAR مستقل.

---

## نمونه‌های کاربردی (Quick Examples)

### Build only a single module directory

```bash
./build_phar.sh /path/to/project/Modules/Blog /tmp/Blog.phar
```

### Use module.phar in Laravel `bootstrap/app.php`

```php
$pharPath = base_path('module.phar');
if (file_exists($pharPath)) {
    $loader = require __DIR__.'/../vendor/autoload.php';
    $loader->addPsr4('Modules\\', "phar://{$pharPath}/");
}
```

### ServiceProvider example (inside the main app)

```php
public function register()
{
    // register providers from module if necessary
}

public function boot()
{
    $pharPath = base_path('module.phar');
    $this->loadViewsFrom("phar://{$pharPath}/Blog/Resources/views", 'blog');
}
```

---

## License & Credits

* Creator: **Hossein Mohammadi**
* Script: `build_phar.sh` (provided)

این سند را می‌توانید به عنوان `README.md` در ریشهٔ ریپو قرار دهید. امیدوارم مفید و قابل توسعه باشد — اگر خواستید من این README را به انگلیسی ترجمه کنم یا یک `CONTRIBUTING.md` و `USAGE.md` مجزا بسازم، بگو تا بسازم.
