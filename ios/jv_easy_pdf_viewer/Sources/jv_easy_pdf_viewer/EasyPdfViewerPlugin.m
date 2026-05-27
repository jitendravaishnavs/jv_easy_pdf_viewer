#import "EasyPdfViewerPlugin.h"
#import <PDFKit/PDFKit.h>

static NSString* const kDirectory = @"EasyPdfViewer";
static NSString* const kFilePath = @"file:///";
static NSString* kFileName = @"";

// ── Helpers ────────────────────────────────────────────────────────────────────

/// Resolve a raw path string (absolute or file:// URL) to an NSURL.
static NSURL *urlForPath(NSString *path) {
    if ([path hasPrefix:@"file://"]) {
        return [NSURL URLWithString:path];
    }
    return [NSURL fileURLWithPath:path];
}

/// Extract ~[pad] characters of context around [matchRange] in [text].
/// Returns a string with "…" prepended / appended when truncated.
static NSString *contextSnippet(NSString *text, NSRange matchRange, NSInteger pad) {
    if (!text || text.length == 0) return @"";
    NSInteger start = MAX(0, (NSInteger)matchRange.location - pad);
    NSInteger end   = MIN((NSInteger)text.length,
                          (NSInteger)(matchRange.location + matchRange.length) + pad);
    NSRange   range = NSMakeRange((NSUInteger)start, (NSUInteger)(end - start));
    NSString *snippet = [[text substringWithRange:range]
                          stringByTrimmingCharactersInSet:
                              [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (start > 0)                        snippet = [@"…" stringByAppendingString:snippet];
    if ((NSUInteger)end < text.length)    snippet = [snippet stringByAppendingString:@"…"];
    return snippet;
}

// ──────────────────────────────────────────────────────────────────────────────

@implementation EasyPdfViewerPlugin

+ (void)registerWithRegistrar:(NSObject<FlutterPluginRegistrar>*)registrar {
    FlutterMethodChannel *channel =
        [FlutterMethodChannel methodChannelWithName:@"easy_pdf_viewer_plugin"
                                    binaryMessenger:[registrar messenger]];
    EasyPdfViewerPlugin *instance = [[EasyPdfViewerPlugin alloc] init];
    [registrar addMethodCallDelegate:instance channel:channel];
}

- (void)handleMethodCall:(FlutterMethodCall *)call result:(FlutterResult)result {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        if ([@"getPage" isEqualToString:call.method]) {
            size_t pageNumber = (size_t)[call.arguments[@"pageNumber"] intValue];
            NSString *filePath = call.arguments[@"filePath"];
            result([self getPage:filePath ofPage:pageNumber]);

        } else if ([@"getNumberOfPages" isEqualToString:call.method]) {
            NSString *filePath    = call.arguments[@"filePath"];
            NSNumber *clearCache  = call.arguments[@"clearCacheDir"];
            result([self getNumberOfPages:filePath clearCacheDir:clearCache]);

        } else if ([@"clearCacheDir" isEqualToString:call.method]) {
            [self clearCacheDir];
            result(nil);

        } else if ([@"searchText" isEqualToString:call.method]) {
            NSString *filePath   = call.arguments[@"filePath"];
            NSString *searchText = call.arguments[@"searchText"];
            BOOL caseSensitive   = [call.arguments[@"caseSensitive"] boolValue];
            BOOL wholeWord       = [call.arguments[@"wholeWord"] boolValue];
            result([self searchText:searchText
                             inFile:filePath
                      caseSensitive:caseSensitive
                          wholeWord:wholeWord]);

        } else {
            result(FlutterMethodNotImplemented);
        }
    });
}

// ── Cache helpers ──────────────────────────────────────────────────────────────

- (void)clearCacheDir {
    NSArray  *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *docs  = [paths firstObject];
    NSString *dir   = [docs stringByAppendingPathComponent:kDirectory];
    if ([[NSFileManager defaultManager] fileExistsAtPath:dir]) {
        NSError *err;
        [[NSFileManager defaultManager] removeItemAtPath:dir error:&err];
        if (err) NSLog(@"[EasyPdfViewerPlugin] clearCacheDir error: %@", err);
    }
}

// ── Page count ────────────────────────────────────────────────────────────────

- (NSString *)getNumberOfPages:(NSString *)url clearCacheDir:(NSNumber *)clearCacheDir {
    NSURL *src = urlForPath(url);
    if (![url containsString:kFilePath]) {
        src = [NSURL URLWithString:[kFilePath stringByAppendingString:url]];
    }
    CGPDFDocumentRef pdf = CGPDFDocumentCreateWithURL((__bridge CFURLRef)src);
    size_t count = CGPDFDocumentGetNumberOfPages(pdf);
    CGPDFDocumentRelease(pdf);

    NSArray  *paths = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES);
    NSString *tmp   = [paths firstObject];
    NSString *dir   = [tmp stringByAppendingPathComponent:kDirectory];
    if ([clearCacheDir boolValue]) [self clearCacheDir];

    NSError *err;
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
                               withIntermediateDirectories:YES
                                                attributes:nil
                                                     error:&err];
    kFileName = [[NSUUID UUID] UUIDString];
    return [NSString stringWithFormat:@"%zd", count];
}

// ── Page render ───────────────────────────────────────────────────────────────

- (NSString *)getPage:(NSString *)url ofPage:(size_t)pageNumber {
    NSURL *src;
    if ([url containsString:kFilePath]) {
        src = [NSURL URLWithString:url];
    } else {
        src = [NSURL URLWithString:[kFilePath stringByAppendingString:url]];
    }
    CGPDFDocumentRef pdf   = CGPDFDocumentCreateWithURL((__bridge CFURLRef)src);
    size_t           total = CGPDFDocumentGetNumberOfPages(pdf);
    if (pageNumber > total) pageNumber = total;

    NSArray  *paths = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES);
    NSString *tmp   = [paths firstObject];
    NSString *dir   = [tmp stringByAppendingPathComponent:kDirectory];
    NSError  *err;
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
                               withIntermediateDirectories:YES
                                                attributes:nil
                                                     error:&err];

    CGPDFPageRef page     = CGPDFDocumentGetPage(pdf, pageNumber);
    CGPDFPageRetain(page);
    CGRect sourceRect     = CGPDFPageGetBoxRect(page, kCGPDFMediaBox);
    CGFloat dpi           = 300.0 / 72.0;
    CGFloat w             = sourceRect.size.width  * dpi;
    CGFloat h             = sourceRect.size.height * dpi;

    NSString *filePath = [tmp stringByAppendingPathComponent:
                          [NSString stringWithFormat:@"%@/%@-%d.png", kDirectory, kFileName, (int)pageNumber]];

    UIGraphicsBeginImageContext(CGSizeMake(w, h));
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGContextSetInterpolationQuality(ctx, kCGInterpolationHigh);
    CGContextSetRGBFillColor(ctx, 1, 1, 1, 1);
    CGContextFillRect(ctx, CGContextGetClipBoundingBox(ctx));
    CGContextTranslateCTM(ctx, 0, h);
    CGContextScaleCTM(ctx, dpi, -dpi);
    CGContextSaveGState(ctx);
    CGContextDrawPDFPage(ctx, page);
    CGContextRestoreGState(ctx);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();

    [UIImagePNGRepresentation(img) writeToFile:filePath atomically:YES];
    CGPDFPageRelease(page);
    CGPDFDocumentRelease(pdf);
    return filePath;
}

// ── Text search ───────────────────────────────────────────────────────────────
//
// Returns an ordered array of NSDictionary, one per individual match:
//   { "page": <1-indexed NSNumber>, "context": <NSString snippet ~160 chars> }
//
// Options:
//   caseSensitive — when NO, uses NSCaseInsensitiveSearch
//   wholeWord     — wraps the query in \b…\b regex boundaries

- (NSArray<NSDictionary *> *)searchText:(NSString *)searchText
                                  inFile:(NSString *)filePath
                           caseSensitive:(BOOL)caseSensitive
                               wholeWord:(BOOL)wholeWord {

    if (!filePath || !searchText || searchText.length == 0) return @[];

    NSURL *url = urlForPath(filePath);
    PDFDocument *doc = [[PDFDocument alloc] initWithURL:url];
    if (!doc) {
        NSLog(@"[EasyPdfViewerPlugin] searchText: cannot open %@", filePath);
        return @[];
    }

    // ── Build PDFKit search options ────────────────────────────────────────
    NSString *queryForPDFKit  = searchText;
    NSStringCompareOptions pdfOpts = 0;

    if (wholeWord) {
        // PDFKit supports NSRegularExpressionSearch — wrap in word boundaries.
        NSString *escaped = [NSRegularExpression escapedPatternForString:searchText];
        queryForPDFKit    = [NSString stringWithFormat:@"\\b%@\\b", escaped];
        pdfOpts           = NSRegularExpressionSearch;
        if (!caseSensitive) pdfOpts |= NSCaseInsensitiveSearch;
    } else {
        pdfOpts = caseSensitive ? 0 : NSCaseInsensitiveSearch;
    }

    NSArray<PDFSelection *> *selections =
        [doc findString:queryForPDFKit withOptions:pdfOpts];

    // Options used later for context extraction (plain string lookup).
    NSStringCompareOptions ctxOpts = caseSensitive ? 0 : NSCaseInsensitiveSearch;

    NSMutableArray<NSDictionary *> *hits = [NSMutableArray array];

    for (PDFSelection *sel in selections) {
        PDFPage  *pdfPage  = sel.pages.firstObject;
        if (!pdfPage) continue;

        NSInteger pageIdx  = [doc indexForPage:pdfPage]; // 0-based
        NSInteger pageNum  = pageIdx + 1;                // 1-based for Dart

        // ── Context extraction ─────────────────────────────────────────────
        NSString *matchStr = sel.string ?: searchText;   // actual matched text
        NSString *pageText = pdfPage.string ?: @"";
        NSString *snippet  = @"";

        if (pageText.length > 0) {
            // Locate match within the page text.
            NSRange found = [pageText rangeOfString:matchStr options:ctxOpts];
            if (found.location != NSNotFound) {
                snippet = contextSnippet(pageText, found, 80);
            } else {
                // Fallback: first 160 chars of page text.
                NSUInteger maxLen = MIN((NSUInteger)160, pageText.length);
                snippet = [pageText substringToIndex:maxLen];
                if (maxLen < pageText.length) snippet = [snippet stringByAppendingString:@"…"];
            }
        }

        [hits addObject:@{@"page": @(pageNum), @"context": snippet}];
    }

    return hits;
}

@end
