# postgresql

Use this package when your queries are written with sql and run against PostgreSQL, or when you need PostgreSQL features the standard SQL layer doesn't have: arrays, JSONB, full-text search, window functions, triggers and LISTEN/NOTIFY.

Class: composition.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €2,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/postgresql", branch: "main")`
- `.product(name: "PostgreSQL Wire", package: "postgresql")`
- `.product(name: "PostgreSQL SQL", package: "postgresql")`
- `.product(name: "PostgreSQL", package: "postgresql")`
- `.product(name: "PostgreSQL Migrations", package: "postgresql")`
- `.product(name: "PostgreSQL Fill", package: "postgresql")`
- `.product(name: "PostgreSQL Test Support", package: "postgresql")`

Module `Async` here has the same name as the one of vapor/core; to use both, write:

`.product(name: "Async", package: "core", moduleAliases: ["Async": "VaporAsync"])`

Module `Either` here has the same name as the one of pointfreeco/swift-prelude; to use both, write:

`.product(name: "Either", package: "swift-prelude", moduleAliases: ["Either": "PointFreeEither"])`

Module `Path` here has the same name as the one of mxcl/path.swift; to use both, write:

`.product(name: "Path", package: "path.swift", moduleAliases: ["Path": "MXPath"])`

Module `Path` here has the same name as the one of mxcl/swift-sh, and no alias is known to build both into one app.

Module `Storage` here has the same name as the one of supabase/supabase-swift; to use both, write:

`.product(name: "Storage", package: "supabase-swift", moduleAliases: ["Storage": "SupabaseStorage"])`

Module `Tagged` here has the same name as the one of pointfreeco/swift-tagged; to use both, write:

`.product(name: "Tagged", package: "swift-tagged", moduleAliases: ["Tagged": "PointFreeTagged"])`

Module `XML` here has the same name as the one of apple/swift-mmio, and no alias is known to build both into one app.

## Products

- `PostgreSQL Wire` (library)
- `PostgreSQL SQL` (library)
- `PostgreSQL` (library)
- `PostgreSQL Migrations` (library)
- `PostgreSQL Fill` (library)
- `PostgreSQL Test Support` (library)

## Traits

- `Socket`
- `Tagged`

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### PostgreSQL

- `PostgreSQL.Configuration` (struct)
- `PostgreSQL.Configuration.Error` (enum)
- `PostgreSQL.Configuration.Error.Part` (enum)
- `PostgreSQL.Configuration.Host` (enum)
- `PostgreSQL.Configuration.Source` (enum)
- `PostgreSQL.Configuration.Source.Error` (struct)
- `PostgreSQL.Configuration.TLS` (struct)
- `PostgreSQL.Configuration.TLS.Certificate` (enum)
- `PostgreSQL.Configuration.TLS.Mode` (enum)
- `PostgreSQL.Configuration.Timeout` (struct)
- `PostgreSQL.Connection` (struct)
- `PostgreSQL.Cursor` (struct)
- `PostgreSQL.Database` (struct)
- `PostgreSQL.Error` (struct)
- `PostgreSQL.Error.Code` (struct)
- `PostgreSQL.Error.Code.Duplicate` (struct)
- `PostgreSQL.Error.Code.Invalid` (struct)
- `PostgreSQL.Error.Code.Shutdown` (struct)
- `PostgreSQL.Error.Code.Undefined` (struct)
- `PostgreSQL.Error.Code.Violation` (struct)
- `PostgreSQL.Error.Kind` (enum)
- `PostgreSQL.Notification.Stream` (struct)
- `PostgreSQL.Notification.Stream.Iterator` (struct)
- `PostgreSQL.Row` (struct)

### PostgreSQL_Fill

- `PostgreSQL.Fill` (struct)
- `PostgreSQL.Fill.Gap` (struct)
- `PostgreSQL.Fill.Growth` (struct)
- `PostgreSQL.Fill.Growth.Answer` (struct)
- `PostgreSQL.Fill.Growth.Column` (struct)
- `PostgreSQL.Fill.Growth.Request` (struct)
- `PostgreSQL.Fill.Growth.Unmeasured` (struct)
- `PostgreSQL.Fill.Pin` (struct)
- `PostgreSQL.Fill.Report` (struct)

### PostgreSQL_Migrations

- `PostgreSQL.Schemas` (struct)
- `PostgreSQL.Schemas.Failure` (enum)
- `PostgreSQL.Schemas.Member` (struct)

### PostgreSQL_SQL

- `Optional.Element` (typealias)
- `PostgreSQL.Array` (struct)
- `PostgreSQL.Basis` (enum)
- `PostgreSQL.Binary` (enum)
- `PostgreSQL.Binary.Encoding` (enum)
- `PostgreSQL.Collation` (enum)
- `PostgreSQL.Collection` (protocol)
- `PostgreSQL.Comparison` (enum)
- `PostgreSQL.Creation` (enum)
- `PostgreSQL.Declarable` (protocol)
- `PostgreSQL.Declaration` (struct)
- `PostgreSQL.Dependence` (enum)
- `PostgreSQL.Function` (struct)
- `PostgreSQL.Handling` (enum)
- `PostgreSQL.Identifier` (struct)
- `PostgreSQL.Identifier.Error` (enum)
- `PostgreSQL.Index` (enum)
- `PostgreSQL.Isolation` (enum)
- `PostgreSQL.JSON` (enum)
- `PostgreSQL.JSON.Document` (protocol)
- `PostgreSQL.JSON.Format` (enum)
- `PostgreSQL.JSON.Missing` (enum)
- `PostgreSQL.JSON.Operators` (enum)
- `PostgreSQL.JSON.Placement` (enum)
- `PostgreSQL.JSON.Row` (struct)
- `PostgreSQL.JSON.Text` (struct)
- `PostgreSQL.JSONB` (struct)
- `PostgreSQL.Math` (enum)
- `PostgreSQL.Math.Angle` (enum)
- `PostgreSQL.Notification` (enum)
- `PostgreSQL.Notification.Change` (struct)
- `PostgreSQL.Notification.Channel` (struct)
- `PostgreSQL.Notification.Operation` (enum)
- `PostgreSQL.Notification.Rows` (enum)
- `PostgreSQL.Pattern` (enum)
- `PostgreSQL.Pattern.Sensitivity` (enum)
- `PostgreSQL.Regression` (enum)
- `PostgreSQL.Scale` (enum)
- `PostgreSQL.Search` (enum)
- `PostgreSQL.Search.Configuration` (struct)
- `PostgreSQL.Search.Document` (protocol)
- `PostgreSQL.Search.Headline` (struct)
- `PostgreSQL.Search.Headline.Fragments` (struct)
- `PostgreSQL.Search.Headline.Selection` (struct)
- `PostgreSQL.Search.Headline.Words` (struct)
- `PostgreSQL.Search.Normalization` (struct)
- `PostgreSQL.Search.Normalization.Logarithmic` (struct)
- `PostgreSQL.Search.Query` (struct)
- `PostgreSQL.Search.Source` (struct)
- `PostgreSQL.Search.Syntax` (enum)
- `PostgreSQL.Search.Vector` (struct)
- `PostgreSQL.Search.Weight` (enum)
- `PostgreSQL.Series` (enum)
- `PostgreSQL.Subquery` (enum)
- `PostgreSQL.Subquery.Quantified` (struct)
- `PostgreSQL.Subquery.Quantifier` (enum)
- `PostgreSQL.Text` (enum)
- `PostgreSQL.Timestamp` (enum)
- `PostgreSQL.Timestamp.Field` (struct)
- `PostgreSQL.Timestamp.Precision` (enum)
- `PostgreSQL.Trigger` (struct)
- `PostgreSQL.Trigger.Event` (struct)
- `PostgreSQL.Trigger.Level` (enum)
- `PostgreSQL.Trigger.Timing` (enum)
- `PostgreSQL.UUID` (enum)

### PostgreSQL_Test_Support

- `PostgreSQL.Fault` (enum)
- `PostgreSQL.Test` (enum)
- `PostgreSQL.Test.Cancellation` (enum)
- `PostgreSQL.Test.Database` (enum)
- `PostgreSQL.Test.Database.Alone` (struct)
- `PostgreSQL.Test.Database.Scope` (struct)

### PostgreSQL_Wire

- `PostgreSQL` (struct)
- `PostgreSQL.Wire` (enum)
- `PostgreSQL.Wire.Backend` (enum)
- `PostgreSQL.Wire.Backend.Authentication` (enum)
- `PostgreSQL.Wire.Column` (struct)
- `PostgreSQL.Wire.Encryption` (enum)
- `PostgreSQL.Wire.Error` (enum)
- `PostgreSQL.Wire.Field` (struct)
- `PostgreSQL.Wire.Field.Internal` (enum)
- `PostgreSQL.Wire.Field.Value` (struct)
- `PostgreSQL.Wire.Format` (enum)
- `PostgreSQL.Wire.Frontend` (enum)
- `PostgreSQL.Wire.Handle` (enum)
- `PostgreSQL.Wire.Kind` (struct)
- `PostgreSQL.Wire.Kind.Array` (enum)
- `PostgreSQL.Wire.Parameter` (struct)
- `PostgreSQL.Wire.Query` (struct)
- `PostgreSQL.Wire.Query.Event` (enum)
- `PostgreSQL.Wire.Query.Failure` (enum)
- `PostgreSQL.Wire.Query.State` (enum)
- `PostgreSQL.Wire.Reader` (struct)
- `PostgreSQL.Wire.Reader.Phase` (enum)
- `PostgreSQL.Wire.Startup` (struct)
- `PostgreSQL.Wire.Startup.Event` (enum)
- `PostgreSQL.Wire.Startup.Failure` (enum)
- `PostgreSQL.Wire.Startup.State` (enum)
- `PostgreSQL.Wire.Transaction` (enum)
- `PostgreSQL.Wire.Value` (struct)
- `PostgreSQL.Wire.Version` (struct)
