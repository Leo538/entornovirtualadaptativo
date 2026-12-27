FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src
COPY Directory.Build.props .
COPY Domain/Domain.csproj Domain/
COPY Application/Application.csproj Application/
COPY Infrastructure/Infrastructure.csproj Infrastructure/
COPY Api/Api.csproj Api/
RUN dotnet restore Api/Api.csproj
COPY Domain/ Domain/
COPY Application/ Application/
COPY Infrastructure/ Infrastructure/
COPY Api/ Api/
RUN dotnet publish Api/Api.csproj --no-restore -c Release -o /api

FROM build AS pruebas
COPY Archivo.slnx .
COPY Tests/ Tests/
RUN dotnet restore Tests/Tests.csproj
ENTRYPOINT ["dotnet", "test", "Tests/Tests.csproj", "--no-restore", "--logger", "console;verbosity=minimal"]

FROM mcr.microsoft.com/dotnet/aspnet:10.0
WORKDIR /app
COPY --from=build /api/ .
USER $APP_UID
ENTRYPOINT ["dotnet", "Api.dll"]
